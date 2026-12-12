import ReaderDesign
import SwiftUI

enum SourceLoginPageContent: Sendable, Equatable {
    case loading
    case web
    case openFailed
    case loadFailed
    case revoked
}

struct SourceLoginPageUiState: Sendable, Equatable {
    let title: String
    let address: String
    let secure: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let loading: Bool
    let progress: Double
    let content: SourceLoginPageContent
    let toast: String?
}

enum SourceLoginPageIntent: Sendable, Equatable {
    case open
    case back
    case forward
    case refresh
    case finish
}

struct SourceLoginPage<Browser: View>: View {
    let state: SourceLoginPageUiState
    let send: (SourceLoginPageIntent) -> Void
    private let browser: () -> Browser

    init(
        state: SourceLoginPageUiState,
        send: @escaping (SourceLoginPageIntent) -> Void,
        @ViewBuilder browser: @escaping () -> Browser
    ) {
        self.state = state
        self.send = send
        self.browser = browser
    }

    var body: some View {
        ReaderPageScaffold("") {
            SourceBrowserContent(
                title: state.title,
                address: state.address,
                secure: state.secure,
                canGoBack: state.canGoBack,
                canGoForward: state.canGoForward,
                loading: state.loading,
                progress: state.progress,
                onAction: send
            ) {
                browserBody
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("source.browser")
        .overlay(alignment: .bottom) {
            if let toast = state.toast {
                TransientToast(message: toast)
                    .padding(.bottom, CGFloat(ReaderDesignMetrics.sourceLoginToolbarMinHeight))
            }
        }
    }

    @ViewBuilder
    private var browserBody: some View {
        switch state.content {
        case .openFailed:
            PageState(
                state: .failed("无法打开登录页", actionGeneration: 0)
            ) { _ in
                send(.open)
            }
        case .loadFailed:
            PageState(
                state: .failed("登录页未能加载", actionGeneration: 0)
            ) { _ in
                send(.refresh)
            }
        case .revoked:
            PageState(state: .empty("该书源的登录会话已关闭"))
        case .web:
            browser()
                .accessibilityIdentifier("source.browser.web")
        case .loading:
            PageState(state: .loading)
        }
    }
}

struct SourceBrowserContent<Content: View>: View {
    let title: String
    let address: String
    let secure: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let loading: Bool
    let progress: Double
    let onAction: (SourceLoginPageIntent) -> Void
    let content: Content
    @Environment(\.readerTheme) private var theme

    init(
        title: String,
        address: String,
        secure: Bool,
        canGoBack: Bool,
        canGoForward: Bool,
        loading: Bool,
        progress: Double,
        onAction: @escaping (SourceLoginPageIntent) -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.address = address
        self.secure = secure
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.loading = loading
        self.progress = progress
        self.onAction = onAction
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            top
            if loading {
                ProgressView(value: progress)
                    .tint(theme.accentFill)
                    .frame(height: CGFloat(ReaderDesignMetrics.sourceLoginProgressHeight))
                    .clipped()
                    .accessibilityLabel("加载网页")
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            bottom
        }
        .background(theme.background)
    }

    private var top: some View {
        VStack(spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
            Text(title)
                .readerTypography(ReaderDesignMetrics.sourceLoginTitle)
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                ReaderIcon(
                    secure
                        ? ReaderIconRegistry.sourceLoginSecure
                        : ReaderIconRegistry.sourceLoginUnknown,
                    squareSize: CGFloat(ReaderDesignMetrics.sourceLoginLockSize)
                )
                Text(address)
                    .readerTypography(ReaderDesignMetrics.sourceLoginAddress)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityIdentifier("source.browser.address")
            }
            .foregroundStyle(theme.secondaryText)
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.spaceSmall))
            .padding(.vertical, CGFloat(ReaderDesignMetrics.rowBlockSpacing))
            .background(theme.field, in: Capsule())
        }
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
        .padding(.vertical, CGFloat(ReaderDesignMetrics.spaceExtraSmall))
        .frame(
            maxWidth: .infinity,
            minHeight: CGFloat(ReaderDesignMetrics.sourceLoginToolbarMinHeight)
        )
        .background(theme.surface)
        .overlay(alignment: .bottom) { Divider().overlay(theme.divider) }
    }

    private var bottom: some View {
        HStack {
            browserButton(
                "后退",
                ReaderIconRegistry.back,
                id: "source.browser.back",
                disabled: !canGoBack,
                .back
            )
            browserButton(
                "前进",
                ReaderIconRegistry.nextChapter,
                id: "source.browser.forward",
                disabled: !canGoForward,
                .forward
            )
            browserButton(
                "刷新",
                ReaderIconRegistry.refresh,
                id: "source.browser.refresh",
                disabled: false,
                .refresh
            )
            Spacer()
            Button { onAction(.finish) } label: {
                Text("完成")
                    .readerTypography(ReaderDesignMetrics.sourceLoginControlLabel)
                    .foregroundStyle(theme.onAccent)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(theme.accentFill)
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .accessibilityIdentifier("source.browser.done")
        }
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
        .frame(minHeight: CGFloat(ReaderDesignMetrics.sourceLoginToolbarMinHeight))
        .background(theme.surface)
        .overlay(alignment: .top) { Divider().overlay(theme.divider) }
    }

    private func browserButton(
        _ title: String,
        _ icon: ReaderIconMapping,
        id: String,
        disabled: Bool,
        _ action: SourceLoginPageIntent
    ) -> some View {
        Button { onAction(action) } label: {
            ReaderIcon(icon)
                .font(
                    .system(
                        size: CGFloat(ReaderDesignMetrics.sourceLoginActionIconSize),
                        weight: .semibold
                    )
                )
                .frame(
                    width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(disabled ? theme.mutedText : theme.accent)
        .disabled(disabled)
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }
}
