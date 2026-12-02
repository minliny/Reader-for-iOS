import UIKit
import WebKit

@MainActor
final class ReaderEbookWebView: WKWebView {
    var bookmarkAction: (() -> Void)?
    var noteAction: (() -> Void)?
    var bookmarkEnabled = false
    var noteEnabled = false
    var pageScroll: ((Int) -> Bool)?

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        if direction == .left, pageScroll?(1) == true { return true }
        if direction == .right, pageScroll?(-1) == true { return true }
        return super.accessibilityScroll(direction)
    }

    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        var actions: [UIMenuElement] = []
        if bookmarkEnabled { actions.append(UIAction(title: "添加书签") { [weak self] _ in self?.bookmarkAction?() }) }
        if noteEnabled { actions.append(UIAction(title: "高亮与笔记") { [weak self] _ in self?.noteAction?() }) }
        if !actions.isEmpty {
            builder.insertSibling(UIMenu(title: "", options: .displayInline, children: actions), afterMenu: .standardEdit)
        }
    }
}

@MainActor
final class ReaderEbookContainer: UIView {
    private(set) var webView: WKWebView?
    var viewportChanged: (() -> Void)?
    private var measuredSize = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        if measuredSize != bounds.size {
            let previous = measuredSize
            measuredSize = bounds.size
            if previous != .zero { viewportChanged?() }
        }
    }

    func replace(with view: WKWebView?) {
        webView?.removeFromSuperview()
        webView = view
        guard let view else { return }
        mount(view)
    }

    func mount(_ view: WKWebView) {
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = true
        view.frame = bounds; view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(view)
    }
}

@MainActor
final class ReaderEbookWeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: (any WKScriptMessageHandler)?
    init(_ target: any WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

/// A cancelled native JS call can still be awaiting a WebKit Promise. Keep one
/// small drain fence per active WK, without retaining the Reader owner or WK.
/// A different WK supersedes an already cancelled old document's fence; its
/// late callback cannot clear the new document's request or replay any action.
@MainActor
final class ReaderEbookJavaScriptGate {
    private(set) var pendingRequest: ReaderEbookJavaScriptRequest?

    func hasPendingCall(for web: WKWebView) -> Bool { pendingRequest?.belongs(to: web) == true }

    func call(_ web: WKWebView, script: String, arguments: [String: Any] = [:]) async throws -> Any? {
        try Task.checkCancellation()
        if let pendingRequest {
            guard !pendingRequest.belongs(to: web), pendingRequest.isCancelled else { throw ReaderEbookError.resourceLimit }
        }
        let request = ReaderEbookJavaScriptRequest(webView: web) { [weak self] finished in
            guard self?.pendingRequest === finished else { return }
            self?.pendingRequest = nil // Drain metadata only; never replay a turn.
        }
        pendingRequest = request
        let value = try await request.call(web, script: script, arguments: arguments)
        try Task.checkCancellation()
        return value
    }

    func cancel() { pendingRequest?.cancel() }
    func retire() { pendingRequest?.cancel(); pendingRequest = nil }
}

/// Cancelling resumes Reader's waiter, not WebKit's internal Promise. The
/// native completion captures only this request weakly. Once its continuation
/// is released, it cannot keep a suspended Reader Task/owner/WK/image alive.
@MainActor
final class ReaderEbookJavaScriptRequest {
    private weak var webView: WKWebView?
    private var continuation: CheckedContinuation<Any?, Error>?
    private var cancelled = false
    var isCancelled: Bool { cancelled }
    private var started = false
    private(set) var isDrained = false
    private let didFinishNative: (ReaderEbookJavaScriptRequest) -> Void

    init(webView: WKWebView, didFinishNative: @escaping (ReaderEbookJavaScriptRequest) -> Void = { _ in }) {
        self.webView = webView; self.didFinishNative = didFinishNative
    }

    func belongs(to web: WKWebView) -> Bool { webView === web }

    func call(_ web: WKWebView, script: String, arguments: [String: Any]) async throws -> Any? {
        try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { (waiting: CheckedContinuation<Any?, Error>) in
                guard !cancelled, !Task.isCancelled, !started, belongs(to: web) else {
                    cancel(); waiting.resume(throwing: CancellationError()); return
                }
                continuation = waiting; started = true
                web.callAsyncJavaScript(script, arguments: arguments, in: nil, in: .defaultClient) { [weak self] result in
                    guard let self else { return }
                    let waiting = self.continuation; self.continuation = nil
                    self.finishNative()
                    guard !self.cancelled else { return }
                    switch result {
                    case let .success(value): waiting?.resume(returning: value)
                    case let .failure(error): waiting?.resume(throwing: error)
                    }
                }
            }
        }, onCancel: { Task { @MainActor [weak self] in self?.cancel() } })
    }

    func cancel() {
        guard !cancelled else { return }
        cancelled = true
        let waiting = continuation; continuation = nil
        waiting?.resume(throwing: CancellationError())
        if !started { finishNative() }
    }

    private func finishNative() {
        guard !isDrained else { return }
        isDrained = true
        didFinishNative(self)
    }
}

/// WK has no public cancellation API for takeSnapshot. Cancelling the Swift
/// waiter resumes it immediately, releases its continuation and ignores late
/// pixels. The owner retains only this small native fence until WK calls back,
/// preventing a cancelled operation from starting overlapping snapshot work.
@MainActor
final class ReaderEbookSnapshotRequest {
    private var continuation: CheckedContinuation<UIImage, Error>?
    private var cancelled = false
    private var started = false
    private var nativeFinished = false
    private let didFinishNative: (ReaderEbookSnapshotRequest) -> Void

    init(didFinishNative: @escaping (ReaderEbookSnapshotRequest) -> Void = { _ in }) {
        self.didFinishNative = didFinishNative
    }

    func capture(_ web: WKWebView, configuration: WKSnapshotConfiguration) async throws -> UIImage {
        try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<UIImage, Error>) in
                guard !cancelled, !Task.isCancelled else {
                    cancel(); continuation.resume(throwing: CancellationError()); return
                }
                self.continuation = continuation
                started = true
                web.takeSnapshot(with: configuration) { [weak self] image, error in
                    guard let self else { return }
                    let waiting = self.continuation; self.continuation = nil
                    self.finishNative()
                    guard !self.cancelled else { return }
                    if let error { waiting?.resume(throwing: error) }
                    else if let image, ReaderEbookPageTurn.accepts(image) { waiting?.resume(returning: image) }
                    else { waiting?.resume(throwing: ReaderEbookError.resourceLimit) }
                }
            }
        }, onCancel: { Task { @MainActor [weak self] in self?.cancel() } })
    }

    func cancel() {
        guard !cancelled else { return }
        cancelled = true
        let waiting = continuation; continuation = nil
        waiting?.resume(throwing: CancellationError())
        if !started { finishNative() }
    }

    private func finishNative() {
        guard !nativeFinished else { return }
        nativeFinished = true
        didFinishNative(self)
    }
}
