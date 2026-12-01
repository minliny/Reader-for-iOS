import Foundation
import ReaderDesign
import SwiftUI

enum DownloadPageChapterState: String, Sendable {
    case missing, queued, paused, inProgress, cached, completed, failed, cancelled

    var title: String {
        switch self {
        case .missing: "未执行"
        case .queued: "排队中"
        case .paused: "已暂停"
        case .inProgress: "下载中"
        case .cached: "已有正文缓存"
        case .completed: "已完成"
        case .failed: "失败"
        case .cancelled: "已取消"
        }
    }
}

struct DownloadPageChapterUiState: Identifiable, Sendable {
    let index: Int64
    let title: String
    let state: DownloadPageChapterState
    var navigable = true

    var id: Int64 { index }
}

struct DownloadPageBookUiState: Identifiable, Sendable {
    let book: ReaderBookUiState
    let total: Int
    let chapters: [DownloadPageChapterUiState]
    var active = false
    var recovering = false

    var id: ReaderBookUiState.Identity { book.id }
    var completed: Int { chapters.count { $0.state == .completed } }
    var failed: Int { chapters.count { $0.state == .failed } }
    var unexecuted: Int {
        chapters.count { $0.state == .missing || $0.state == .queued }
    }
    var canStart: Bool {
        !active && !recovering && chapters.contains {
            $0.navigable && [.missing, .cached, .failed, .cancelled].contains($0.state)
        }
    }
}

struct DownloadStorageUiState: Sendable, Equatable {
    let totalBytes: Int64
    let cleanableBytes: Int64
}

enum DownloadChapterControl: String, Sendable {
    case pause, resume, cancel

    var title: String {
        switch self {
        case .pause: "暂停"
        case .resume: "继续"
        case .cancel: "取消"
        }
    }

    var icon: ReaderIconMapping {
        switch self {
        case .pause: ReaderIconRegistry.pause
        case .resume: ReaderIconRegistry.resume
        case .cancel: ReaderIconRegistry.stop
        }
    }
}

enum DownloadManagementPageIntent: Sendable {
    case start(ReaderBookUiState.Identity)
    case control(book: ReaderBookUiState.Identity, chapter: Int64, action: DownloadChapterControl)
    case cleanup
    case prepare(ReaderBookUiState.Identity)
    case retry(Int)
    case recover(generation: Int, action: Int)
}

struct DownloadManagementPage<Cover: View>: View {
    let state: DownloadManagementPageUiState
    let send: (DownloadManagementPageIntent) -> Void
    private let cover: (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    @Environment(\.readerTheme) private var theme
    @State private var collapsed: Set<ReaderBookUiState.Identity> = []
    @State private var expanded: Set<ReaderBookUiState.Identity> = []

    init(
        state: DownloadManagementPageUiState,
        send: @escaping (DownloadManagementPageIntent) -> Void,
        @ViewBuilder cover: @escaping (ReaderBookUiState, CGFloat, CGFloat, CGFloat) -> Cover
    ) {
        self.state = state
        self.send = send
        self.cover = cover
    }

    var body: some View {
        ReaderPageScaffold("", overlayState: state.overlay) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                    if let storage = state.storage {
                        cacheSummary(storage)
                    }
                    if state.books.isEmpty {
                        PageState(state: state.stage) { send(.retry($0)) }
                            .frame(minHeight: 220)
                    }
                    ForEach(Array(state.books.enumerated()), id: \.element.id) { offset, item in
                        book(item, offset: offset)
                    }
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(theme.background)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("m2-download-page")
        } boundedOverlay: {
            VStack(spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                if let recovery = state.recovery {
                    RecoveryNotice(
                        title: recovery.title,
                        message: recovery.message,
                        generation: recovery.generation,
                        action: recovery.action,
                        availability: recovery.availability,
                        onAction: { generation, action in
                            send(.recover(generation: generation, action: action))
                        }
                    )
                }
                if let toast = state.toast {
                    TransientToast(message: toast)
                }
            }
            .padding(CGFloat(ReaderDesignMetrics.spaceSmall))
        }
    }

    private func cacheSummary(_ storage: DownloadStorageUiState) -> some View {
        HStack(alignment: .center, spacing: CGFloat(ReaderDesignMetrics.controlInlineSpacing)) {
            ReaderIcon(ReaderIconRegistry.storage)
                .foregroundStyle(theme.accent)
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                Text("正文缓存")
                    .readerTypography(ReaderDesignMetrics.downloadSectionLabel)
                let total = ByteCountFormatter.string(
                    fromByteCount: storage.totalBytes,
                    countStyle: .file
                )
                let available = ByteCountFormatter.string(
                    fromByteCount: storage.cleanableBytes,
                    countStyle: .file
                )
                Text("共 \(total) · 可清理 \(available)")
                    .readerTypography(ReaderDesignMetrics.downloadMetadata)
                    .foregroundStyle(theme.secondaryText)
            }
            Spacer(minLength: 0)
            ReaderButton("清理", kind: .quiet) {
                send(.cleanup)
            }
            .disabled(storage.cleanableBytes <= 0)
            .accessibilityIdentifier("m2-download-cleanup")
        }
        .padding(.horizontal, CGFloat(ReaderDesignMetrics.cardPadding))
        .padding(.vertical, CGFloat(ReaderDesignMetrics.spaceExtraSmall))
        .background(
            theme.elevated,
            in: .rect(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
        )
    }

    private func book(_ item: DownloadPageBookUiState, offset: Int) -> some View {
        let showingChapters = state.expandedByDefault
            ? !collapsed.contains(item.id)
            : expanded.contains(item.id)
        return ReaderCard {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                HStack(alignment: .center, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    cover(
                        item.book,
                        CGFloat(ReaderDesignMetrics.downloadCoverWidth),
                        CGFloat(ReaderDesignMetrics.downloadCoverHeight),
                        CGFloat(ReaderDesignMetrics.downloadCoverRadius)
                    )
                    VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                        Text(item.book.title)
                            .readerTypography(ReaderDesignMetrics.downloadSheetTitle)
                            .accessibilityAddTraits(.isHeader)
                            .lineLimit(2)
                        Text(item.book.displaySource)
                            .readerTypography(ReaderDesignMetrics.downloadMetadata)
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(2)
                        Text(
                            item.recovering
                                ? "原任务待核对"
                                : item.active ? "下载进行中" : "\(item.total) 章"
                        )
                        .readerTypography(ReaderDesignMetrics.downloadSectionLabel)
                        .foregroundStyle(item.recovering ? theme.warning : theme.accent)
                    }
                    Spacer(minLength: 0)
                    Button {
                        toggle(item.id, showingChapters: showingChapters)
                    } label: {
                        ReaderIcon(
                            showingChapters
                                ? ReaderIconRegistry.collapse
                                : ReaderIconRegistry.expand
                        )
                        .foregroundStyle(theme.accent)
                        .frame(
                            width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                            height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showingChapters ? "收起章节任务" : "展开章节任务")
                }
                if item.total > 0 {
                    DownloadProgressSurface(
                        total: item.total,
                        completed: item.completed,
                        failed: item.failed,
                        unexecuted: item.unexecuted
                    )
                }
                if item.canStart {
                    ReaderButton("开始下载", systemImage: "arrow.down.circle") {
                        send(.start(item.id))
                    }
                    .accessibilityIdentifier("m2-download-start-\(offset)")
                }
                if item.chapters.isEmpty, state.canPrepare {
                    ReaderButton("查看章节下载", kind: .quiet) {
                        send(.prepare(item.id))
                    }
                    .accessibilityIdentifier("m2-download-prepare-\(offset)")
                }
                if showingChapters {
                    if item.chapters.isEmpty {
                        Text("暂无可下载的目录")
                            .readerTypography(ReaderDesignMetrics.downloadMetadata)
                            .foregroundStyle(theme.secondaryText)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(item.chapters) { chapter in
                                row(chapter, book: item)
                            }
                        }
                    }
                }
            }
        }
    }

    private func toggle(_ id: ReaderBookUiState.Identity, showingChapters: Bool) {
        if state.expandedByDefault {
            if showingChapters {
                collapsed.insert(id)
            } else {
                collapsed.remove(id)
            }
        } else if showingChapters {
            expanded.remove(id)
        } else {
            expanded.insert(id)
        }
    }

    private func row(
        _ chapter: DownloadPageChapterUiState,
        book: DownloadPageBookUiState
    ) -> some View {
        let actions = controls(for: chapter.state)
        return VStack(spacing: 0) {
            Divider()
            HStack(spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(chapter.title)
                        .readerTypography(ReaderDesignMetrics.downloadChapterTitle)
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(2)
                    Text(chapter.state.title)
                        .readerTypography(ReaderDesignMetrics.downloadMetadata)
                        .foregroundStyle(
                            chapter.state == .failed
                                ? theme.danger
                                : theme.secondaryText
                        )
                        .accessibilityIdentifier("m2-download-state-\(chapter.index)")
                }
                Spacer(minLength: 0)
                ForEach(actions, id: \.rawValue) { action in
                    Button {
                        send(.control(
                            book: book.id,
                            chapter: chapter.index,
                            action: action
                        ))
                    } label: {
                        ReaderIcon(action.icon)
                            .frame(
                                width: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                                height: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                            )
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(action == .cancel ? theme.danger : theme.accent)
                    .accessibilityLabel("\(action.title)《\(chapter.title)》")
                    .accessibilityIdentifier("m2-download-\(action.rawValue)-\(chapter.index)")
                }
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.downloadChapterRowHeight))
        }
    }

    private func controls(for state: DownloadPageChapterState) -> [DownloadChapterControl] {
        switch state {
        case .queued, .inProgress: [.pause, .cancel]
        case .paused: [.resume, .cancel]
        case .failed, .cancelled: [.resume]
        case .completed, .cached, .missing: []
        }
    }
}

struct DownloadManagementPageUiState: Sendable {
    let books: [DownloadPageBookUiState]
    var storage: DownloadStorageUiState?
    var stage: ReaderPageState = .empty("书架暂无在线下载")
    var expandedByDefault = true
    var canPrepare = false
    var recovery: DownloadPageRecoveryUiState?
    var toast: String?
    var foregroundOccupied = false

    var overlay: ReaderOverlayState {
        ReaderOverlayState(
            passiveVisible: recovery != nil || toast != nil,
            foregroundOccupied: foregroundOccupied
        )
    }
}

struct DownloadPageRecoveryUiState: Sendable {
    let title: String
    let message: String
    let generation: Int
    let action: ReaderRecoveryAction?
    let availability: Bool
}

private struct DownloadProgressSurface: View {
    let total: Int
    let completed: Int
    let failed: Int
    let unexecuted: Int
    @Environment(\.readerTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
            GeometryReader { geometry in
                let progress = min(1, Double(completed + failed) / Double(max(1, total)))
                let completedFraction = min(
                    progress,
                    Double(completed) / Double(max(1, total))
                )
                let radius = CGFloat(ReaderDesignMetrics.downloadProgressTrackRadius)
                ZStack(alignment: .leading) {
                    theme.progressTrack
                    theme.danger.frame(width: geometry.size.width * progress)
                    theme.accentFill.frame(width: geometry.size.width * completedFraction)
                }
                .clipShape(.rect(cornerRadius: radius))
            }
            .frame(height: CGFloat(ReaderDesignMetrics.downloadProgressTrackHeight))
            Text("已完成 \(completed) · 失败 \(failed) · 未执行 \(unexecuted)")
                .readerTypography(ReaderDesignMetrics.downloadMetadata)
                .foregroundStyle(theme.secondaryText)
                .accessibilityIdentifier("m2-download-progress-counts")
        }
        .accessibilityElement(children: .contain)
    }
}
