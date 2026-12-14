import Observation
import ReaderCoreBridge
import ReaderDesign
import SwiftUI

struct SourceReportRow: Identifiable {
    let sourceId: String
    let name: String
    let report: M2SourceCheckReport?
    var stale = false
    var error: String?

    var id: String { sourceId }

    var filter: SourceReportFilter {
        if stale { return .notExecuted }
        if error != nil || report?.steps.contains(where: { $0.status == .fail }) == true { return .failed }
        // A requested step that was not verifiable (blocked, cancelled, or a content kind the
        // text reader does not support) keeps the row out of `.passed`, matching Android.
        if report?.steps.contains(where: {
            $0.requested && ($0.status == .blocked || $0.status == .cancelled || $0.status == .notSupported)
        } == true) {
            return .notExecuted
        }
        if report?.steps.contains(where: { $0.status == .pass }) == true { return .passed }
        return .notExecuted
    }
}

enum SourceReportFilter: String, CaseIterable, Identifiable {
    case all, passed, failed, notExecuted

    var id: Self { self }

    var label: String {
        switch self {
        case .all: "全部"
        case .passed: "通过"
        case .failed: "失败"
        case .notExecuted: "未执行"
        }
    }

    var tone: SourceStatusBadge.Tone {
        switch self {
        case .passed: .success
        case .failed: .failure
        case .all, .notExecuted: .neutral
        }
    }
}

/// Retained by the app-scoped coordinator. Each completed row comes from
/// a source.check.run completion, and navigation does not cancel the batch.
@MainActor
@Observable
final class SourceCheckBatch {
    private(set) var rows: [SourceReportRow] = []
    private(set) var running = false
    private(set) var revision = 0

    var completed: Int { rows.filter { $0.filter == .passed }.count }
    var failed: Int { rows.filter { $0.filter == .failed }.count }

    func forget(_ sourceId: String) {
        rows.removeAll { $0.sourceId == sourceId }
    }

    func start(sources: [M2SourceListEntry], levels: [M2SourceCheckRunParamsLevelsItem],
               keyword: String?, coordinator: SourceManagementCoordinator) {
        guard !running, !sources.isEmpty, !levels.isEmpty else { return }
        rows = sources.map { .init(sourceId: $0.sourceId, name: $0.name, report: nil) }
        running = true
        Task {
            defer {
                running = false
                revision += 1
            }
            for source in sources {
                do {
                    let result = try await coordinator.check(.init(
                        reportVersion: .v2, mode: .search, sourceIds: [source.sourceId],
                        keyword: keyword, keywordOverride: keyword.map { _ in true },
                        timeoutMs: 15_000, levels: levels
                    ))
                    let match = result.results.first { $0.sourceId == source.sourceId }
                    update(source, report: match?.report, error: match?.report == nil ? "书源未返回检测结果" : nil)
                } catch {
                    update(source, report: nil, error: "检测请求未完成")
                }
            }
        }
    }

    private func update(_ source: M2SourceListEntry, report: M2SourceCheckReport?, error: String?) {
        guard let row = rows.firstIndex(where: { $0.sourceId == source.sourceId }) else { return }
        rows[row] = .init(sourceId: source.sourceId, name: source.name, report: report, error: error)
    }
}

extension SourceReportRow {
    var pageState: SourceReportRowPageUiState {
        let statuses = Dictionary(
            uniqueKeysWithValues: (report?.steps ?? []).map { ($0.level, $0) }
        )
        return SourceReportRowPageUiState(
            sourceId: sourceId,
            name: name,
            filter: filter.page,
            stale: stale,
            error: error,
            steps: M2SourceCheckReportStepsItemLevel.allCases.map { level in
                let status = statuses[level]?.status ?? .notRequested
                return SourceReportStepPageUiState(
                    level: level.rawValue,
                    label: level.label,
                    statusLabel: status.label,
                    tone: status.pageTone,
                    executed: statuses[level]?.executed ?? false,
                    durationMillis: statuses[level]?.durationMs,
                    reason: statuses[level]?.reason.map(\.userFacingSourceDiagnostic)
                )
            }
        )
    }
}

extension SourceReportFilter {
    var page: SourceReportPageFilter {
        switch self {
        case .all: .all
        case .passed: .passed
        case .failed: .failed
        case .notExecuted: .notExecuted
        }
    }
}

struct SourceReportsScreen: View {
    let storedSources: [M2SourceListEntry]
    let batch: SourceCheckBatch
    @State private var selected: SourceReportRow?
    @Environment(\.dismiss) private var dismiss

    private var rows: [SourceReportRow] {
        let stored = storedSources.compactMap(\.latestSourceReport)
        let recent = batch.rows
        let recentIDs = Set(recent.map(\.id))
        return recent + stored.filter { !recentIDs.contains($0.id) }
    }

    var body: some View {
        SourceReportsPage(state: pageState, send: handle)
            .sheet(item: $selected) { row in
                NavigationStack { SourceDiagnosticScreen(row: row, batch: batch) }
            }
    }

    private var pageState: SourceReportsPageUiState {
        SourceReportsPageUiState(
            rows: rows.map(\.pageState),
            running: batch.running,
            completed: batch.completed,
            failed: batch.failed,
            total: batch.rows.count
        )
    }

    private func handle(_ intent: SourceReportsPageIntent) {
        switch intent {
        case .close:
            dismiss()
        case .select(let id):
            selected = rows.first { $0.id == id }
        }
    }
}

struct SourceDiagnosticScreen: View {
    let row: SourceReportRow
    var batch: SourceCheckBatch?
    @Environment(\.dismiss) private var dismiss

    private var current: SourceReportRow {
        batch?.rows.first { $0.id == row.id } ?? row
    }

    var body: some View {
        SourceDiagnosticPage(state: pageState) { intent in
            if intent == .close { dismiss() }
        }
    }

    private var pageState: SourceDiagnosticPageUiState {
        let isLoading = batch?.running == true && current.error == nil
            && batch?.rows.contains(where: { $0.id == row.id }) == true
        return SourceDiagnosticPageUiState(
            name: current.name,
            stale: current.stale,
            error: current.error,
            loading: isLoading,
            steps: current.pageState.steps
        )
    }
}

struct SourceCheckOptions: View {
    let count: Int
    let onConfirm: ([M2SourceCheckRunParamsLevelsItem], String?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SourceCheckOptionsPage(
            state: SourceCheckOptionsPageUiState(
                count: count,
                levels: M2SourceCheckRunParamsLevelsItem.allCases.map {
                    SourceCheckLevelPageUiState(
                        id: $0.rawValue,
                        title: "\($0.rawValue) \(M2SourceCheckReportStepsItemLevel(rawValue: $0.rawValue)?.label ?? "")"
                    )
                }
            )
        ) { intent in
            switch intent {
            case .cancel:
                dismiss()
            case .confirm(let levels, let keyword):
                onConfirm(
                    M2SourceCheckRunParamsLevelsItem.allCases.filter {
                        levels.contains($0.rawValue)
                    },
                    keyword
                )
                dismiss()
            }
        }
    }
}

extension M2SourceListEntry {
    var latestSourceReport: SourceReportRow? {
        guard let latest = checkReports?.max(by: { $0.checkedAtMs < $1.checkedAtMs }) else { return nil }
        return .init(sourceId: sourceId, name: name, report: latest.report, stale: latest.stale)
    }
}

private extension M2SourceCheckReportStepsItemLevel {
    var label: String {
        switch self {
        case .l1: "书源规则"
        case .l2: "搜索结果"
        case .l3: "书籍详情"
        case .l4: "章节目录"
        case .l5: "正文内容"
        }
    }
}

private extension M2SourceCheckReportStepsItemStatus {
    var label: String {
        switch self {
        case .pass: "通过"
        case .fail: "失败"
        case .notRequested: "未选择"
        case .notSupported: "不支持"
        case .blocked: "前置受阻"
        case .cancelled: "已取消"
        }
    }

    var pageTone: SourceReportPageTone {
        switch self {
        case .pass: .success
        case .fail: .failure
        case .blocked, .cancelled: .warning
        case .notRequested, .notSupported: .neutral
        }
    }
}

private extension String {
    var userFacingSourceDiagnostic: String {
        switch self {
        case "SOURCE_DISABLED": "书源已停用"
        case "HTTP_ERROR": "服务响应失败"
        case "TIMEOUT": "请求超时"
        case "CAPABILITY_UNAVAILABLE": "所需平台能力不可用"
        case "LOGIN_REQUIRED": "需要登录后重新检测"
        case "no_search_results": "没有找到匹配结果"
        default: "可检查当前层级规则后重新检测。"
        }
    }
}
