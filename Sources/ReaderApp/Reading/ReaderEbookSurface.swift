import SwiftUI
import UIKit
import WebKit
import CoreText

/// Original EPUB/MOBI XHTML and CSS are rendered by system WebKit. Core owns
/// the original entry, chapter window, versions and one scalar position space.
struct ReaderEbookSurface: UIViewRepresentable {
    let document: ReaderEbookDocument
    let content: ReaderChapterContent
    let archiveReader: ReaderEbookArchiveReader
    let scalarOffset: UInt64
    let restorationID: UUID
    let fontSize: CGFloat
    let lineHeight: CGFloat
    let horizontalInset: CGFloat
    var safeLeft: CGFloat = 0
    var safeRight: CGFloat = 0
    let bottomInset: CGFloat
    let paper: ReaderPaperPalette
    let positionChanged: (UInt64) -> Void
    let selectionChanged: (UInt64, UInt64, String) -> Void
    let centerTapped: () -> Void
    let failed: (ReaderEbookError) -> Void
    var bookmarkSelectionAction: (() -> Void)? = nil
    var noteSelectionAction: (() -> Void)? = nil
    var fontName: String? = nil
    var paragraphSpacing: CGFloat = 16
    var letterSpacing: CGFloat = 0
    var firstLineIndentEm: CGFloat = 0
    var alignment: NSTextAlignment = .justified
    var paged = false
    var highlights: [ReaderHighlight] = []
    var pageTurnID: UUID? = nil
    var automaticPageEnabled = false
    var pageCommitted: (UUID, ReaderNativePageOutcome) -> Void = { _, _ in }
    var layoutReady: () -> Void = {}
    var manualInteraction: () -> Void = {}
    var reducePageMotion = false
    var automaticHighlightProgress: Double? = nil
    var transition: ReaderPageTransition = .slide
    var pageBoundary: (Int) -> Void = { _ in }
    var longPressSelectText = true
    var readerFont: UIFont? = nil
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> ReaderEbookContainer { ReaderEbookContainer() }

    func updateUIView(_ container: ReaderEbookContainer, context: Context) {
        let owner = context.coordinator
        owner.parent = self
        if owner.documentIdentity != document.identity {
            owner.install(in: container)
        } else if let webView = container.webView {
            owner.configure(webView)
            owner.updatePageRequest(webView)
        }
    }

    static func dismantleUIView(_ container: ReaderEbookContainer, coordinator: Coordinator) {
        coordinator.retire()
        container.replace(with: nil)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var parent: ReaderEbookSurface
        var documentIdentity: String?
        var restorationID: UUID?
        var pendingRestorationID: UUID?
        var session = ""
        private var bridge: ReaderEbookResourceBridge?
        var activeView: WKWebView?
        var appearance = ""
        var appliedAppearance = ""
        var layoutAppearance = ""
        var layoutToken = UUID().uuidString
        var retired = false
        private var initialNavigationAdmitted = false
        private var fontName = ""
        private var fontURL = ""
        private var fontReady = false
        private var fontTask: Task<Void, Never>?
        var layoutIsReady = false
        private var entryScriptIsReady = false
        private var lastPageTurn: UUID?
        var activePageTurn: UUID?
        var manualPage = false
        var hasSelection = false
        weak var container: ReaderEbookContainer?
        var pageGeneration = UUID()
        var pageEpoch = 0
        var pageCallback: ((UUID, ReaderNativePageOutcome) -> Void)?
        var pageStartOffset: CGPoint?
        var pageAnimation: ReaderEbookPageTurn?
        var snapshotTask: Task<Void, Never>?
        var snapshotGeneration: UUID?
        var nativeSnapshotRequest: ReaderEbookSnapshotRequest?
        let pageJavaScript = ReaderEbookJavaScriptGate()
        var snapshotShield: UIImageView?
        var queuedManualDirection: (direction: Int, interactive: Bool, drag: UUID?)?
        var pagePan: UIPanGestureRecognizer?
        private var pageStyle = ""
        var pageDirection = 0
        var panIdentity: UUID?
        var panTracking = false
        var panDirection = 0
        var panStart: CGFloat = 0
        var panDelta = CGPoint.zero
        var panRelease: Bool?
        var panVelocity: CGFloat = 0
        var panBoundary: Int?
        var curlPager: ReaderEbookCurlPager?
        var curlDestinations: [Int: CurlDestination] = [:]
        var curlPreparedKey: String?
        var curlTurnIdentity: UUID?
        var curlFinished: Bool?
        var curlArmed = false
        var curlDirection = 0
        var curlPreparationOffset: CGPoint?
        var curlPreparationSuspended = false
        var curlPaper: UIColor?
        struct CurlDestination {
            let offset: CGPoint
            let scalar: UInt64
            let geometry: String
        }

        init(_ parent: ReaderEbookSurface) { self.parent = parent }

        func install(in container: ReaderEbookContainer) {
            retire()
            self.container = container
            retired = false
            initialNavigationAdmitted = false
            layoutIsReady = false
            entryScriptIsReady = false
            lastPageTurn = nil
            fontName = ""
            fontURL = ""
            fontReady = false
            appearance = ""
            appliedAppearance = ""
            layoutAppearance = ""
            layoutToken = UUID().uuidString
            pageStyle = ""
            curlPreparationSuspended = false
            documentIdentity = parent.document.identity
            restorationID = parent.restorationID
            let bridge = ReaderEbookResourceBridge(reader: parent.archiveReader)
            self.bridge = bridge
            session = bridge.origin
            do {
                try parent.document.validate(content: parent.content)
                let sourceScalars = parent.document.documentCanonicalContent.unicodeScalars
                let lower = sourceScalars.index(sourceScalars.startIndex, offsetBy: Int(parent.document.chapterStartScalar))
                let upper = sourceScalars.index(sourceScalars.startIndex, offsetBy: Int(parent.document.chapterEndScalar))
                let original = String(sourceScalars[lower..<upper])
                let edits = try ReaderEbookTextEdits.changes(original: original, processed: parent.content.content)
                let encodedEdits = try JSONSerialization.jsonObject(with: JSONEncoder().encode(edits))
                var options = metrics()
                options["session"] = session
                options["canonical"] = parent.document.documentCanonicalContent
                options["start"] = parent.document.chapterStartScalar
                options["end"] = parent.document.chapterEndScalar
                options["content"] = parent.content.content
                options["original"] = original
                options["scalarCount"] = parent.content.scalarCount
                options["edits"] = encodedEdits
                options["offset"] = min(parent.scalarOffset, parent.content.scalarCount)
                let source = try ReaderEbookScript.bootstrap(configuration: options)
                let configuration = WKWebViewConfiguration()
                configuration.websiteDataStore = .nonPersistent()
                configuration.defaultWebpagePreferences.allowsContentJavaScript = false
                configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
                configuration.setURLSchemeHandler(bridge, forURLScheme: "reader-ebook")
                configuration.userContentController.add(ReaderEbookWeakMessageHandler(self),
                    contentWorld: .defaultClient, name: "readerEbook")
                configuration.userContentController.addUserScript(WKUserScript(source: ReaderEbookScript.viewport,
                    injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
                configuration.userContentController.addUserScript(WKUserScript(source: source,
                    injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))
                let webView = ReaderEbookWebView(frame: .zero, configuration: configuration)
                let menuSession = session
                webView.bookmarkAction = { [weak self, weak webView] in
                    guard let self, let webView, !self.retired, self.session == menuSession,
                          self.activeView === webView, self.hasSelection else { return }
                    self.parent.bookmarkSelectionAction?()
                }
                webView.noteAction = { [weak self, weak webView] in
                    guard let self, let webView, !self.retired, self.session == menuSession,
                          self.activeView === webView, self.hasSelection else { return }
                    self.parent.noteSelectionAction?()
                }
                activeView = webView
                webView.navigationDelegate = self
                webView.isOpaque = false
                webView.backgroundColor = .clear
                webView.scrollView.backgroundColor = .clear
                webView.scrollView.contentInsetAdjustmentBehavior = .never
                webView.scrollView.delegate = self
                webView.scrollView.showsVerticalScrollIndicator = false
                webView.scrollView.alwaysBounceVertical = true
                webView.accessibilityIdentifier = "reading-ebook-body"
                webView.accessibilityLabel = "电子书正文"
                container.replace(with: webView)
                let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
                pan.maximumNumberOfTouches = 1
                pan.delegate = self
                container.addGestureRecognizer(pan)
                pagePan = pan
                container.viewportChanged = { [weak self, weak webView] in
                    guard let self, let webView, self.activeView === webView else { return }
                    self.layoutIsReady = false
                    self.curlPreparationSuspended = false
                    self.cancelPage(webView)
                }
                (webView as? ReaderEbookWebView)?.pageScroll = { [weak self, weak webView] direction in
                    guard let self, let webView, self.activeView === webView, self.parent.paged else { return false }
                    self.parent.manualInteraction()
                    self.advancePage(webView, direction: direction, request: nil)
                    return true
                }
                configure(webView)
                updateFont(webView)
                let url = try ReaderEbookResourcePath.url(entry: parent.document.entryPath, origin: session)
                let expectedSession = session
                // Install a compiled network block list before opening the
                // original document. A source book cannot request HTTP assets,
                // submit forms, run scripts, or borrow the online-source session.
                WKContentRuleListStore.default().compileContentRuleList(
                    forIdentifier: "reader-local-ebook-network-v2",
                    // WebKit's content-rule regular-expression subset rejects
                    // alternation. Independent literal prefixes retain the
                    // policy without preventing original-entry navigation.
                    encodedContentRuleList: #"[{"trigger":{"url-filter":"^http:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^https:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^ws:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^wss:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^ftp:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^file:"},"action":{"type":"block"}}]"#
                ) { [weak self, weak webView] rule, error in
                    guard let self, let webView, !self.retired,
                          self.session == expectedSession, self.activeView === webView else { return }
                    guard error == nil, let rule else {
                        let native = error as NSError?
                        self.fail(.networkPolicyCompilation(domain: native?.domain ?? "WebKit", code: native?.code ?? -1))
                        return
                    }
                    webView.configuration.userContentController.add(rule)
                    webView.load(URLRequest(url: url))
                }
            } catch let error as ReaderEbookError {
                fail(error)
            } catch {
                fail(.invalidDocument)
            }
        }

        func configure(_ webView: WKWebView) {
            guard !retired else { return }
            let style = "\(parent.paged)|\(parent.transition.rawValue)|\(parent.reduceMotion || parent.reducePageMotion)"
            if pageStyle != style {
                if !pageStyle.isEmpty { cancelPage(webView) }
                pageStyle = style
            }
            // Physical page destinations come from WebKit caret/viewport
            // geometry. Its vertical scroll paging is a different behavior.
            webView.scrollView.isPagingEnabled = false
            webView.scrollView.isScrollEnabled = !parent.paged
            webView.scrollView.decelerationRate = .normal
            // The document root consumes this same frozen paper via metrics.
            // Keep the native backing consistent during loading and snapshots;
            // opaque WK content must not rely on this backing to colour HTML.
            webView.isOpaque = true
            webView.backgroundColor = UIColor(parent.paper.paper)
            webView.scrollView.backgroundColor = UIColor(parent.paper.paper)
            pagePan?.isEnabled = parent.paged && !hasSelection && pendingRestorationID == nil && restorationID == parent.restorationID
            if !usesNativeCurl { retireCurl(webView) }
            if !parent.longPressSelectText && hasSelection {
                hasSelection = false
                parent.selectionChanged(0, 0, "")
            }
            (webView as? ReaderEbookWebView)?.bookmarkEnabled = parent.bookmarkSelectionAction != nil && hasSelection
            (webView as? ReaderEbookWebView)?.noteEnabled = parent.noteSelectionAction != nil && hasSelection
            updateFont(webView)
            var options = metrics()
            var layoutOptions = options
            layoutOptions.removeValue(forKey: "highlights")
            layoutOptions.removeValue(forKey: "automaticHighlightProgress")
            layoutOptions.removeValue(forKey: "paged")
            layoutOptions.removeValue(forKey: "layoutToken")
            if let layoutData = try? JSONSerialization.data(withJSONObject: layoutOptions, options: [.sortedKeys]),
               let layoutSignature = String(data: layoutData, encoding: .utf8), layoutSignature != layoutAppearance {
                if !layoutAppearance.isEmpty {
                    cancelPage(webView)
                    layoutToken = UUID().uuidString
                    options["layoutToken"] = layoutToken
                }
                layoutAppearance = layoutSignature
                layoutIsReady = false
                curlPreparationSuspended = false
            }
            guard let data = try? JSONSerialization.data(withJSONObject: options, options: [.sortedKeys]),
                  let signature = String(data: data, encoding: .utf8) else { return }
            // Native settings and font registration can precede navigation.
            // Only the authenticated entry ready event admits JS options.
            guard entryScriptIsReady else { return }
            if signature != appearance {
                appearance = signature
                appliedAppearance = ""
                let expectedSession = session
                webView.callAsyncJavaScript("window.__readerEbook?.configure(options)", arguments: ["options": options],
                    in: nil, in: .defaultClient) { [weak self, weak webView] result in
                        guard let self, let webView, !self.retired, self.activeView === webView,
                              self.session == expectedSession, self.appearance == signature else { return }
                        guard case .success = result else { self.fail(.positionMismatch); return }
                        self.appliedAppearance = signature
                        self.configure(webView)
                        self.updatePageRequest(webView)
                    }
                return
            }
            // All synchronous style/font/layout cancellation has finished.
            // A current options callback AND the matching real layout-ready
            // event are required before restoring against that DOM geometry.
            guard appliedAppearance == signature, fontReady, layoutIsReady else { return }
            if restorationID != parent.restorationID {
                if pendingRestorationID != parent.restorationID { restore(webView) }
                return
            }
            if pendingRestorationID == nil, usesNativeCurl { prepareCurl(webView) }
        }

        private func updateFont(_ webView: WKWebView) {
            let requested = parent.readerFont?.fontName ?? parent.fontName ?? ReaderTypography.readingFont(size: parent.fontSize).fontName
            guard requested != fontName, let bridge else { return }
            layoutIsReady = false
            cancelPage(webView)
            fontName = requested
            fontReady = false
            fontTask?.cancel()
            if requested == UIFont.systemFont(ofSize: parent.fontSize).fontName {
                // The system face already exists in the WebKit process. Its
                // platform CSS family preserves system fallback and does not
                // extract Apple's private system font collections.
                fontURL = ""
                fontReady = true
                appearance = ""
                return
            }
            let expectedSession = session
            fontTask = Task { [weak self, weak webView] in
                do {
                    let url = try await bridge.registerFont(postScriptName: requested)
                    guard let self, let webView, !Task.isCancelled, !self.retired,
                          self.session == expectedSession, self.fontName == requested,
                          self.activeView === webView else { return }
                    self.fontURL = url.absoluteString
                    self.fontReady = true
                    self.appearance = ""
                    self.configure(webView)
                } catch is CancellationError {} catch {
                    guard let self, !Task.isCancelled, self.session == expectedSession else { return }
                    let native = error as NSError
                    self.fail(.fontResourceFailure(domain: native.domain, code: native.code))
                }
            }
        }

        func updatePageRequest(_ webView: WKWebView) {
            guard pendingRestorationID == nil, restorationID == parent.restorationID,
                  appliedAppearance == appearance else { return }
            if !parent.automaticPageEnabled {
                if activePageTurn != nil { cancelPage(webView) }
                return
            }
            guard layoutIsReady, let id = parent.pageTurnID, id != lastPageTurn else { return }
            lastPageTurn = id
            advancePage(webView, direction: 1, request: id)
        }

        func restore(_ webView: WKWebView) {
            guard !retired, activeView === webView else { return }
            let requested = parent.restorationID
            guard pendingRestorationID != requested else { return }
            cancelPage(webView)
            let generation = pageGeneration, expectedSession = session
            pendingRestorationID = requested
            webView.callAsyncJavaScript("""
                const api=window.__readerEbook;
                if(!api||typeof api.restore!=='function')return null;
                api.restore(offset);return scrollY;
                """, arguments: ["offset": min(parent.scalarOffset, parent.content.scalarCount)],
                in: nil, in: .defaultClient) { [weak self, weak webView] result in
                    guard let self, let webView, !self.retired, self.activeView === webView,
                          self.session == expectedSession, self.pageGeneration == generation,
                          self.pendingRestorationID == requested, self.parent.restorationID == requested else { return }
                    self.pendingRestorationID = nil
                    guard case let .success(value) = result else { self.fail(.positionMismatch); return }
                    // An entry may not have installed its script yet. Its
                    // actual ready callback will consume the same restoration.
                    if value == nil || value is NSNull { return }
                    guard let y = value as? NSNumber, y.doubleValue.isFinite, y.doubleValue >= 0 else {
                        self.fail(.positionMismatch); return
                    }
                    // JS scrollTo alone can leave UIKit at the old offset.
                    // Synchronize its original DOM target before any snapshot
                    // preparation captures and later restores a native origin.
                    webView.scrollView.setContentOffset(CGPoint(x: 0, y: CGFloat(y.doubleValue)), animated: false)
                    self.restorationID = requested
                    self.configure(webView)
                }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard !retired, message.frameInfo.isMainFrame,
                  let body = message.body as? [String: Any], body["session"] as? String == session,
                  let kind = body["kind"] as? String else { return }
            switch kind {
            case "ready":
                entryScriptIsReady = true
                guard fontReady else { return }
                // Font preparation may finish before the original entry runs
                // its initial user script. Require that entry's actual layout
                // to report the current font; an earlier native configure call
                // against an empty page cannot count as applying the font.
                guard let value = body["value"] as? [String: Any], value["fontURL"] as? String == fontURL,
                      value["systemFont"] as? Bool == usesSystemFont,
                      value["layoutToken"] as? String == layoutToken else {
                    appearance = ""
                    if let activeView { configure(activeView) }
                    return
                }
                layoutIsReady = true
                if let webView = activeView { configure(webView); updatePageRequest(webView) }
                if !usesNativeCurl { parent.layoutReady() }
            case "manual":
                parent.manualInteraction()
                // The matching native pan owns this paged touch stream. Its
                // earlier JS touchstart can arrive after native .began.
                if usesNativeCurl, curlPager?.isTurning == true { break }
                if usesNativeCurl, snapshotTask == nil { break }
                if !panTracking, let activeView { cancelPage(activeView) }
            case "page":
                guard parent.paged, let number = body["value"] as? NSNumber, let webView = activeView else { return }
                parent.manualInteraction()
                advancePage(webView, direction: number.intValue < 0 ? -1 : 1, request: nil)
            case "inlineImage":
                guard let value = body["value"] as? [String: Any],
                      let id = value["id"] as? String, let ordinal = Int(id), ordinal >= 0, ordinal < 512,
                      let source = value["source"] as? String, let bridge, let webView = activeView else { return }
                let expectedSession = session
                Task { [weak self, weak webView] in
                    guard let self, let webView else { return }
                    do {
                        let url = try await bridge.registerInlineImage(source)
                        guard !self.retired, self.session == expectedSession, self.activeView === webView else { return }
                        webView.callAsyncJavaScript("window.__readerEbook?.inlineImage(id,url)",
                            arguments: ["id": id, "url": url.absoluteString], in: nil, in: .defaultClient, completionHandler: nil)
                    } catch {
                        // This image keeps its original, geometry-preserving
                        // missing-illustration state; the chapter stays usable.
                    }
                }
            case "position":
                guard pendingRestorationID == nil, restorationID == parent.restorationID,
                      appliedAppearance == appearance, curlPreparationOffset == nil, curlTurnIdentity == nil else { return }
                guard let number = body["value"] as? NSNumber, number.doubleValue.isFinite,
                      number.doubleValue >= 0, number.uint64Value <= parent.content.scalarCount else { return }
                parent.positionChanged(number.uint64Value)
            case "selection":
                guard !(body["value"] is NSNull) else {
                    hasSelection = false
                    parent.selectionChanged(0, 0, "")
                    if let activeView { configure(activeView) }
                    return
                }
                guard parent.longPressSelectText, let selection = body["value"] as? [String: Any],
                      let start = selection["start"] as? NSNumber, let end = selection["end"] as? NSNumber,
                      start.doubleValue.isFinite, end.doubleValue.isFinite, start.doubleValue >= 0,
                      start.uint64Value < end.uint64Value, end.uint64Value <= parent.content.scalarCount else { return }
                hasSelection = true
                if let activeView { cancelPage(activeView) }
                parent.manualInteraction()
                // The selected string is derived from current Core content,
                // never accepted as an independently authoritative DOM value.
                let scalars = parent.content.content.unicodeScalars
                let lower = scalars.index(scalars.startIndex, offsetBy: Int(start.uint64Value))
                let upper = scalars.index(scalars.startIndex, offsetBy: Int(end.uint64Value))
                parent.selectionChanged(start.uint64Value, end.uint64Value, String(scalars[lower..<upper]))
                if let activeView { configure(activeView) }
            case "center": parent.centerTapped()
            case "failure":
                let value = body["value"] as? [String: Any]
                let stage = value?["stage"] as? String ?? "script"
                let reason = value?["reason"] as? String ?? body["value"] as? String ?? "unknown"
                fail(.scriptFailure(stage: String(stage.prefix(64)), reason: String(reason.prefix(256))))
            default: break
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard !retired, let url = navigationAction.request.url,
                  (try? ReaderEbookResourcePath.entry(url: url, origin: session)) != nil else {
                decisionHandler(.cancel)
                return
            }
            if navigationAction.navigationType == .linkActivated {
                // Fragment links in this exact original entry remain native.
                // Cross-entry links require Core's directory target contract.
                let allowed = (try? ReaderEbookResourcePath.entry(url: url, origin: session)) == parent.document.entryPath
                decisionHandler(allowed ? .allow : .cancel)
            } else {
                let currentEntry = (try? ReaderEbookResourcePath.entry(url: url, origin: session)) == parent.document.entryPath
                let allowed = currentEntry && !initialNavigationAdmitted
                    && navigationAction.targetFrame?.isMainFrame != false && navigationAction.navigationType == .other
                if allowed { initialNavigationAdmitted = true }
                decisionHandler(allowed ? .allow : .cancel)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            guard activeView === webView else { return }
            let native = error as NSError
            if native.code != NSURLErrorCancelled {
                fail(.navigationFailure(domain: native.domain, code: native.code, provisional: false))
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            guard activeView === webView else { return }
            let native = error as NSError
            if native.code != NSURLErrorCancelled {
                fail(.navigationFailure(domain: native.domain, code: native.code, provisional: true))
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            if activeView === webView { fail(.resourceLimit) }
        }

        func retire() {
            if let activeView { cancelPage(activeView) }
            if let activeView { retireCurl(activeView) }
            retired = true
            entryScriptIsReady = false
            fontTask?.cancel(); fontTask = nil
            activePageTurn = nil; manualPage = false; hasSelection = false
            if let pagePan { pagePan.view?.removeGestureRecognizer(pagePan) }
            pagePan = nil
            container?.viewportChanged = nil
            container = nil
            bridge?.retire()
            bridge = nil
            activeView?.stopLoading()
            pageJavaScript.retire()
            activeView?.navigationDelegate = nil
            activeView?.scrollView.delegate = nil
            activeView?.configuration.userContentController.removeScriptMessageHandler(forName: "readerEbook", contentWorld: .defaultClient)
            activeView?.configuration.userContentController.removeAllUserScripts()
            activeView = nil
        }

        private func fail(_ error: ReaderEbookError) {
            guard !retired else { return }
            let callback = parent.failed
            let expectedSession = session
            retire()
            DispatchQueue.main.async { [weak self] in
                guard self?.session == expectedSession else { return }
                callback(error)
            }
        }

        private func metrics() -> [String: Any] {
            let ranges = parent.highlights.compactMap { mark -> [String: Int]? in
                guard let scope = mark.positionScope, scope.sourceId == parent.content.sourceId,
                      scope.bookId == parent.content.bookId, scope.chapterIndex == parent.content.chapterIndex,
                      scope.bodyVersion == parent.content.bodyVersion, scope.processingVersion == parent.content.processingVersion,
                      mark.chapterPos >= 0, mark.chapterPosEnd > mark.chapterPos,
                      UInt64(mark.chapterPosEnd) <= parent.content.scalarCount else { return nil }
                return ["start": Int(mark.chapterPos), "end": Int(mark.chapterPosEnd)]
            }
            return ["fontSize": parent.fontSize, "lineHeight": parent.lineHeight,
             "horizontalInset": parent.horizontalInset, "leftInset": max(0, parent.horizontalInset - parent.safeLeft),
             "rightInset": max(0, parent.horizontalInset - parent.safeRight), "topInset": 8,
             "fontURL": fontURL, "paragraphSpacing": parent.paragraphSpacing,
             "fontVariations": Self.variations(parent.readerFont),
             "systemFont": usesSystemFont,
             "layoutToken": layoutToken,
             "letterSpacing": parent.letterSpacing, "firstLineIndentEm": parent.firstLineIndentEm,
             "alignment": parent.alignment == .justified ? "justify" : "left", "paged": parent.paged,
             "longPressSelectText": parent.longPressSelectText,
             "highlights": ranges, "automaticHighlightProgress": parent.automaticHighlightProgress as Any? ?? NSNull(),
             "bottomInset": parent.bottomInset, "dark": parent.paper.theme.isDark,
             "paper": Self.cssColor(UIColor(parent.paper.paper)),
             "ink": Self.hex(UIColor(parent.paper.ink)), "meta": Self.hex(UIColor(parent.paper.meta)),
             "selection": Self.cssColor(UIColor(parent.paper.selection)), "reduceMotion": parent.reduceMotion || parent.reducePageMotion]
        }

        /// CSS consumes the frozen selection's original alpha. Converting it
        /// to RGB first would make WK highlights opaque on every paper.
        static func cssColor(_ color: UIColor) -> String {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.getRed(&r, green: &g, blue: &b, alpha: &a)
            return "rgba(\(Int((r * 255).rounded())),\(Int((g * 255).rounded())),\(Int((b * 255).rounded())),\(Double(a)))"
        }

        private static func hex(_ color: UIColor) -> String {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.getRed(&r, green: &g, blue: &b, alpha: &a)
            return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        }

        private var usesSystemFont: Bool {
            let requested = parent.readerFont?.fontName ?? parent.fontName ?? ReaderTypography.readingFont(size: parent.fontSize).fontName
            return requested == UIFont.systemFont(ofSize: parent.fontSize).fontName
        }

        private static func variations(_ font: UIFont?) -> [String: Double] {
            guard let font, let values = CTFontCopyVariation(font as CTFont) as? [NSNumber: NSNumber] else { return [:] }
            var result: [String: Double] = [:]
            for (axis, number) in values where number.doubleValue.isFinite {
                let code = axis.uint32Value
                let bytes = [UInt8((code >> 24) & 255), UInt8((code >> 16) & 255), UInt8((code >> 8) & 255), UInt8(code & 255)]
                guard bytes.allSatisfy({ $0 >= 32 && $0 <= 126 }), let tag = String(bytes: bytes, encoding: .ascii) else { continue }
                result[tag] = number.doubleValue
            }
            return result
        }
    }
}
