import ReaderDesign
import SwiftUI

enum SourceReportPageTone: Sendable, Equatable {
    case neutral
    case success
    case warning
    case failure
}

enum SourceReportPageFilter: String, CaseIterable, Identifiable, Sendable {
    case all, passed, failed, notExecuted

    var id: Self { self }

    var title: String {
        switch self {
        case .all: "全部"
        case .passed: "通过"
        case .failed: "失败"
        case .notExecuted: "未执行"
        }
    }

    var tone: SourceReportPageTone {
        switch self {
        case .passed: .success
        case .failed: .failure
        case .all, .notExecuted: .neutral
        }
    }
}

struct SourceReportStepPageUiState: Identifiable, Sendable, Equatable {
    let level: String
    let label: String
    let statusLabel: String
    let tone: SourceReportPageTone
    let executed: Bool
    let durationMillis: Int64?
    let reason: String?

    var id: String { level }
}

struct SourceReportRowPageUiState: Identifiable, Sendable, Equatable {
    let sourceId: String
    let name: String
    let filter: SourceReportPageFilter
    let stale: Bool
    let error: String?
    let steps: [SourceReportStepPageUiState]

    var id: String { sourceId }
}

struct SourceReportsPageUiState: Sendable, Equatable {
    let rows: [SourceReportRowPageUiState]
    let running: Bool
    let completed: Int
    let failed: Int
    let total: Int
}

enum SourceReportsPageIntent: Sendable, Equatable {
    case close
    case select(String)
}

struct SourceReportsPage: View {
    let state: SourceReportsPageUiState
    let send: (SourceReportsPageIntent) -> Void
    @State private var filter = SourceReportPageFilter.all
    @Environment(\.readerTheme) private var theme

    private var visible: [SourceReportRowPageUiState] {
        state.rows.filter { filter == .all || $0.filter == filter }
    }

    var body: some View {
        ReaderPageScaffold("") {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    ReaderSegmentedControl(
                        options: SourceReportPageFilter.allCases,
                        selection: Binding(
                            get: { filter },
                            set: { filter = $0 }
                        ),
                        title: \.title
                    )
                    .accessibilityIdentifier("source.report.filter")

                    if visible.isEmpty {
                        PageState(state: .empty("该筛选暂无报告"))
                            .frame(minHeight: 220)
                    }
                    ForEach(visible) { row in
                        Button {
                            send(.select(row.id))
                        } label: {
                            rowContent(row)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("source.report.row.\(row.id)")
                    }
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background)
            .safeAreaInset(edge: .bottom) {
                if state.running {
                    ReaderTaskProgress(
                        title: "正在检测书源",
                        completed: state.completed,
                        failed: state.failed,
                        total: state.total
                    )
                    .padding(CGFloat(ReaderDesignMetrics.screenInset))
                }
            }
        }
        .navigationTitle("批量检测报告")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { send(.close) }
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .accessibilityIdentifier("source.reports.close")
            }
        }
    }

    private func rowContent(_ row: SourceReportRowPageUiState) -> some View {
        ReaderCard {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)) {
                HStack {
                    Text(row.name).readerTypography(ReaderDesignMetrics.sourceRowTitle)
                    Spacer()
                    SourceReportPageBadge(
                        label: row.stale ? "已过期" : row.filter.title,
                        tone: row.filter.tone
                    )
                    ReaderIcon(ReaderIconRegistry.drillIn)
                        .foregroundStyle(theme.secondaryText)
                }
                if !row.steps.isEmpty {
                    HStack(spacing: CGFloat(ReaderDesignMetrics.sourceStatusChipGap)) {
                        ForEach(row.steps) { step in
                            SourceReportPageBadge(label: step.level, tone: step.tone)
                                .frame(
                                    minWidth: CGFloat(ReaderDesignMetrics.sourceCheckStageBadgeWidth),
                                    minHeight: CGFloat(ReaderDesignMetrics.sourceCheckStageBadgeHeight)
                                )
                                .accessibilityLabel("\(step.level) \(step.statusLabel)")
                        }
                    }
                } else if let error = row.error {
                    Text(error)
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                        .foregroundStyle(theme.danger)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(theme.primaryText)
        }
    }
}

struct SourceDiagnosticPageUiState: Sendable, Equatable {
    let name: String
    let stale: Bool
    let error: String?
    let loading: Bool
    let steps: [SourceReportStepPageUiState]
}

enum SourceDiagnosticPageIntent: Sendable, Equatable {
    case close
}

struct SourceDiagnosticPage: View {
    let state: SourceDiagnosticPageUiState
    let send: (SourceDiagnosticPageIntent) -> Void
    @Environment(\.readerTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ReaderPageScaffold("") {
            Group {
                if !state.steps.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                            Text(state.name).readerTypography(ReaderDesignMetrics.pageTitle)
                            if state.stale {
                                Text("规则已变更，重新检测可获得当前结果。")
                                    .readerTypography(ReaderDesignMetrics.rowDetail)
                                    .foregroundStyle(theme.secondaryText)
                            }
                            ForEach(state.steps) { step in
                                diagnostic(step)
                            }
                        }
                        .padding(CGFloat(ReaderDesignMetrics.screenInset))
                    }
                } else if state.loading {
                    PageState(state: .loading)
                } else {
                    PageState(state: .empty(state.error ?? "该书源暂无检测报告"))
                }
            }
            .background(theme.background)
        }
        .navigationTitle("层级诊断")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { send(.close) }
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
                    .accessibilityIdentifier("source.report.detail.close")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("source.report.detail")
    }

    private func diagnostic(_ step: SourceReportStepPageUiState) -> some View {
        ReaderCard {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                HStack {
                    Text("\(step.level) · \(step.label)")
                        .readerTypography(ReaderDesignMetrics.rowLabel)
                    Spacer()
                    SourceReportPageBadge(label: step.statusLabel, tone: step.tone)
                }
                if step.executed, let duration = step.durationMillis {
                    Text("耗时 \(duration) ms")
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                        .foregroundStyle(theme.secondaryText)
                }
                if let reason = step.reason {
                    Text(reason)
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("source.report.stage.\(step.level)")
    }
}

struct SourceCheckLevelPageUiState: Identifiable, Sendable, Equatable {
    let id: String
    let title: String
}

struct SourceCheckOptionsPageUiState: Sendable, Equatable {
    let count: Int
    let levels: [SourceCheckLevelPageUiState]
}

enum SourceCheckOptionsPageIntent: Sendable, Equatable {
    case cancel
    case confirm(levels: Set<String>, keyword: String?)
}

struct SourceCheckOptionsPage: View {
    let state: SourceCheckOptionsPageUiState
    let send: (SourceCheckOptionsPageIntent) -> Void
    @State private var selection: Set<String>
    @State private var keyword = ""

    init(state: SourceCheckOptionsPageUiState,
         send: @escaping (SourceCheckOptionsPageIntent) -> Void) {
        self.state = state
        self.send = send
        _selection = State(initialValue: Set(state.levels.map(\.id)))
    }

    var body: some View {
        ReaderPageScaffold("") {
            Form {
                Section("检测范围") {
                    Text("已选 \(state.count) 个书源")
                    ForEach(state.levels) { level in
                        ReaderToggleRow(
                            level.title,
                            isOn: Binding(
                                get: { selection.contains(level.id) },
                                set: { enabled in
                                    if enabled {
                                        selection.insert(level.id)
                                    } else {
                                        selection.remove(level.id)
                                    }
                                }
                            )
                        )
                    }
                }
                Section("搜索关键词") {
                    ReaderTextField(
                        text: $keyword,
                        prompt: "留空使用书源默认关键词",
                        accessibilityIdentifier: "source.check.keyword"
                    )
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("分层检测")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { send(.cancel) }
                    .frame(
                        minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("开始检测") {
                    let input = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
                    send(.confirm(levels: selection, keyword: input.isEmpty ? nil : input))
                }
                .disabled(selection.isEmpty)
                .frame(
                    minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                )
                .accessibilityIdentifier("source.check.confirm")
            }
        }
    }
}

private struct SourceReportPageBadge: View {
    let label: String
    let tone: SourceReportPageTone
    @Environment(\.readerTheme) private var theme

    var body: some View {
        Text(label)
            .readerTypography(ReaderDesignMetrics.sourceTransferBadgeText)
            .foregroundStyle(foreground)
            .padding(.horizontal, CGFloat(ReaderDesignMetrics.sourceTransferBadgeInlinePadding))
            .padding(.vertical, CGFloat(ReaderDesignMetrics.sourceTransferBadgeBlockPadding))
            .background(
                background,
                in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.sourceTransferBadgeRadius))
            )
    }

    private var foreground: Color {
        switch tone {
        case .neutral: theme.secondaryText
        case .success: theme.success
        case .warning: theme.primaryText
        case .failure: theme.danger
        }
    }

    private var background: Color {
        switch tone {
        case .neutral: theme.mutedFill
        case .success: theme.accentTint
        case .warning: theme.field
        case .failure: theme.dangerTint
        }
    }
}
