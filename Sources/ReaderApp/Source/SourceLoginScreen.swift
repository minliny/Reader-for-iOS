import Observation
import ReaderDesign
import ReaderHost
import SwiftUI
import WebKit

@MainActor
@Observable
private final class SourceBrowserProjection {
    var address = "正在打开"
    var secure = false
    var canGoBack = false
    var canGoForward = false
    var loading = true
    var progress = 0.0
    var state = SourceLoginSession.State.loading

    func render(_ session: SourceLoginSession) {
        let page = session.webView
        if let url = page.url, let host = url.host() {
            let port = url.port.map { ":\($0)" } ?? ""
            address = host + port + url.path()
            secure = url.scheme?.lowercased() == "https"
        }
        state = session.state
        canGoBack = state != .revoked && page.canGoBack
        canGoForward = state != .revoked && page.canGoForward
        loading = state == .loading || (state == .ready && page.isLoading)
        progress = min(max(page.estimatedProgress, 0), 1)
    }
}

struct SourceLoginScreen: View {
    let sourceID: String
    let title: String
    let coordinator: SourceManagementCoordinator
    @State private var session: SourceLoginSession?
    @State private var projection = SourceBrowserProjection()
    @State private var didFailToOpen = false
    @State private var finishing = false
    @State private var toast = ReaderToastPresenter()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene

    var body: some View {
        SourceLoginPage(state: pageState, send: handle) {
            if let session {
                SourceWKView(view: session.webView)
            }
        }
        .task { await open() }
        .onDisappear {
            if let session {
                session.onNavigationChange = nil
                coordinator.network?.closeLogin(session)
            }
        }
    }

    private var pageState: SourceLoginPageUiState {
        SourceLoginPageUiState(
            title: title,
            address: projection.address,
            secure: projection.secure,
            canGoBack: projection.canGoBack,
            canGoForward: projection.canGoForward,
            loading: projection.loading,
            progress: projection.progress,
            content: pageContent,
            toast: scene == .active ? toast.message : nil
        )
    }

    private var pageContent: SourceLoginPageContent {
        if didFailToOpen { return .openFailed }
        guard session != nil else { return .loading }
        switch projection.state {
        case .failed, .timedOut:
            return .loadFailed
        case .revoked:
            return .revoked
        case .loading, .ready:
            return .web
        }
    }

    private func handle(_ intent: SourceLoginPageIntent) {
        switch intent {
        case .open:
            Task { await open() }
        case .back:
            if let session, session.webView.canGoBack {
                session.webView.goBack()
            }
        case .forward:
            if let session, session.webView.canGoForward {
                session.webView.goForward()
            }
        case .refresh:
            if let session {
                session.reloadPage()
            } else {
                Task { await open() }
            }
        case .finish:
            finish()
        }
    }

    private func open() async {
        guard session == nil else { return }
        didFailToOpen = false
        projection.loading = true
        do {
            let lease = try await coordinator.beginLogin(sourceId: sourceID)
            guard !Task.isCancelled else {
                coordinator.network?.closeLogin(lease)
                return
            }
            session = lease
            let browserState = projection
            browserState.render(lease)
            lease.onNavigationChange = { [weak lease, weak browserState] in
                if let lease {
                    browserState?.render(lease)
                }
            }
        } catch is CancellationError {
            projection.loading = false
        } catch {
            projection.address = "登录页不可用"
            projection.loading = false
            didFailToOpen = true
        }
    }

    private func finish() {
        guard !finishing else { return }
        guard let session,
              session.state != .revoked,
              let network = coordinator.network else {
            dismiss()
            return
        }
        finishing = true
        toast.dismiss()
        Task {
            defer { finishing = false }
            do {
                try await network.finishLogin(session)
                dismiss()
            } catch {
                toast.show(
                    message: "暂时无法确认登录态同步，请重试。",
                    key: "source-login-finish",
                    feedbackEnabled: true,
                    sceneActive: scene == .active
                )
            }
        }
    }
}

private struct SourceWKView: UIViewRepresentable {
    let view: WKWebView

    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
