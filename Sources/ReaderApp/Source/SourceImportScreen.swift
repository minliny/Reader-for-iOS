import Foundation
import Observation
import ReaderCoreBridge
import ReaderDesign
import ReaderHost
import SwiftUI
import UniformTypeIdentifiers

struct SourceImportBatchRow: Identifiable {
    enum Status: Equatable {
        case pending, imported, failed
    }

    let id: String
    let name: String
    let status: Status
    let error: String?
}

@MainActor
@Observable
final class SourceImportBatch {
    private(set) var running = false
    private(set) var total = 0
    private(set) var completed = 0
    private(set) var failed = 0
    private(set) var unresolved = false
    private(set) var rows: [SourceImportBatchRow] = []

    func startGrouped(_ preview: GroupedSourceImportPreview, selected: Set<String>,
                      strategy: M2SourceGroupedImportParamsStrategy,
                      targetGroupId: String?, targetGroupName: String?,
                      coordinator: SourceManagementCoordinator) {
        guard !running, !selected.isEmpty else { return }
        let candidates = preview.candidates.filter { $0.sourceId.map(selected.contains) == true }
        total = candidates.count
        completed = 0
        failed = 0
        unresolved = false
        rows = candidates.map {
            .init(id: $0.sourceId ?? "", name: $0.name ?? $0.sourceId ?? "书源",
                  status: .pending, error: nil)
        }
        running = true
        Task {
            defer { running = false }
            do {
                let result = try await coordinator.confirmGroupedImport(
                    preview, selected: selected, strategy: strategy,
                    targetGroupId: targetGroupId, targetGroupName: targetGroupName
                )
                guard result.rows.count == total else {
                    throw SourceManagementCoordinator.Failure.invalidDraft
                }
                completed = result.importedCount
                failed = result.failedCount
                rows = result.rows.map { row in
                    return .init(
                        id: row.id, name: row.name,
                        status: row.status == .imported ? .imported : .failed,
                        error: row.error
                    )
                }
            } catch {
                rows = rows.map { .init(id: $0.id, name: $0.name, status: .failed, error: nil) }
                if coordinator.pendingMutation != nil {
                    unresolved = true
                } else {
                    failed = total
                }
            }
        }
    }
}

struct SourceImportScreen: View {
    let coordinator: SourceManagementCoordinator
    let onCommitted: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var mode: SourceImportPageMode = .text
    @State private var document = ""
    @State private var urlText = ""
    @State private var file: URL?
    @State private var importPreview: GroupedSourceImportPreview?
    @State private var selected: Set<String> = []
    @State private var strategy: M2SourceGroupedImportParamsStrategy = .preserve
    @State private var targetGroupID = Self.newGroupTarget
    @State private var targetGroupName = ""
    @State private var busy = false
    @State private var error: String?
    @State private var submitted = false

    private static let newGroupTarget = "__new__"

    private var createsTargetGroup: Bool { targetGroupID == Self.newGroupTarget }

    private var trimmedTargetGroupName: String {
        targetGroupName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var targetReady: Bool {
        guard strategy != .preserve, let importPreview else { return strategy == .preserve }
        if createsTargetGroup {
            return !trimmedTargetGroupName.isEmpty
                && trimmedTargetGroupName.count <= 32
                && !["全部分组", "未分组"].contains(trimmedTargetGroupName)
                && !importPreview.groups.contains { $0.name == trimmedTargetGroupName }
        }
        return importPreview.groups.contains { $0.groupId == targetGroupID }
    }

    var body: some View {
        SourceImportPage(state: pageState, send: handle)
        .onChange(of: coordinator.importBatch.running) { _, running in
            if submitted && !running { onCommitted() }
        }
    }

    private var ready: Bool {
        switch mode {
        case .text: !document.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .file: file != nil
        case .url: urlText.sourceDocumentURL != nil
        }
    }

    private var pageState: SourceImportPageUiState {
        SourceImportPageUiState(
            mode: mode,
            document: document,
            urlText: urlText,
            fileName: file?.lastPathComponent,
            busy: busy,
            canPreview: !busy && ready,
            error: error,
            preview: pagePreview,
            submitted: submitted,
            canConfirm: !selected.isEmpty
                && targetReady
                && !coordinator.importBatch.running,
            batch: pageBatch
        )
    }

    private var pagePreview: SourceImportPagePreviewUiState? {
        guard let importPreview else { return nil }
        let rows: [SourceImportPageCandidateUiState] = importPreview.candidates.compactMap {
            candidate -> SourceImportPageCandidateUiState? in
            guard let id = candidate.sourceId else { return nil }
            return SourceImportPageCandidateUiState(
                id: id,
                name: candidate.name
                    ?? string(candidate.bookSource?["bookSourceName"])
                    ?? id,
                groupName: string(candidate.bookSource?["bookSourceGroup"]),
                exists: importPreview.existingVersions[id] != nil
                    || importPreview.existingWithoutVersion.contains(id)
            )
        }
        return SourceImportPagePreviewUiState(
            rows: rows,
            groups: importPreview.groups.map {
                .init(id: $0.groupId, name: $0.name)
            },
            selected: selected,
            strategy: pageStrategy,
            targetGroupID: targetGroupID,
            targetGroupName: targetGroupName,
            createsTargetGroup: createsTargetGroup,
            targetReady: targetReady
        )
    }

    private var pageStrategy: SourceImportPageGroupStrategy {
        switch strategy {
        case .preserve: .preserve
        case .fill: .fill
        case .all: .all
        }
    }

    private var pageBatch: SourceImportPageBatchUiState {
        let batch = coordinator.importBatch
        return SourceImportPageBatchUiState(
            running: batch.running,
            total: batch.total,
            completed: batch.completed,
            failed: batch.failed,
            unresolved: batch.unresolved,
            rows: batch.rows.map { row in
                let status: SourceImportPageBatchStatus
                switch row.status {
                case .pending:
                    status = .pending
                case .imported:
                    status = .imported
                case .failed:
                    status = .failed
                }
                return SourceImportPageBatchRowUiState(
                    id: row.id,
                    name: row.name,
                    status: status,
                    error: row.error
                )
            }
        )
    }

    private func handle(_ intent: SourceImportPageIntent) {
        switch intent {
        case .close:
            dismiss()
        case .setMode(let value):
            mode = value
        case .setDocument(let value):
            document = value
        case .setURL(let value):
            urlText = value
        case .selectFile(let value):
            file = value
        case .preview:
            prepare()
        case .setSelected(let id, let active):
            if active {
                selected.insert(id)
            } else {
                selected.remove(id)
            }
        case .setStrategy(let value):
            strategy = switch value {
            case .preserve: .preserve
            case .fill: .fill
            case .all: .all
            }
        case .setTargetGroup(let value):
            targetGroupID = value
        case .setTargetGroupName(let value):
            targetGroupName = value
        case .backToInput:
            importPreview = nil
        case .confirm:
            submit()
        case .done:
            onCommitted()
            dismiss()
        }
    }

    private func prepare() {
        guard !busy, ready else { return }
        error = nil
        busy = true
        let inputMode = mode
        let text = document
        let file = file
        let url = urlText.sourceDocumentURL
        Task {
            defer { busy = false }
            do {
                let data: Data
                switch inputMode {
                case .text:
                    data = Data(text.utf8)
                case .file:
                    guard let file else { return }
                    data = try await SourceDocumentFile.read(file)
                case .url:
                    guard let url, let network = coordinator.network else { throw SourceManagementCoordinator.Failure.loginHostUnavailable }
                    let result = try await network.fetch(.init(timeoutMs: 30_000, url: url.absoluteString))
                    guard let status = result.status, (200...299).contains(status) else {
                        throw SourceDocumentFile.Failure.invalidContent
                    }
                    if let body = result.body {
                        data = Data(body.utf8)
                    } else if let encoded = result.bodyBase64,
                              let decoded = Data(base64Encoded: encoded) {
                        data = decoded
                    } else {
                        throw SourceDocumentFile.Failure.invalidContent
                    }
                }
                guard data.count <= 8 * 1_024 * 1_024 else { throw SourceDocumentFile.Failure.exceedsLimit }
                let result = try await coordinator.previewGroupedImport(data)
                importPreview = result
                selected = Set(result.candidates.compactMap(\.sourceId))
                targetGroupID = result.groups.first?.groupId ?? Self.newGroupTarget
            } catch {
                self.error = "未能读取书源。请核对 JSON 格式、文件大小或链接后重试。"
            }
        }
    }

    private func submit() {
        guard let importPreview, !coordinator.importBatch.running, targetReady else { return }
        guard coordinator.pendingMutation == nil else {
            error = "尚有未完成的书源操作，请返回书源列表核对。"
            return
        }
        guard !selected.isEmpty else { return }
        submitted = true
        coordinator.importBatch.startGrouped(
            importPreview, selected: selected, strategy: strategy,
            targetGroupId: strategy == .preserve || createsTargetGroup ? nil : targetGroupID,
            targetGroupName: strategy == .preserve || !createsTargetGroup ? nil : trimmedTargetGroupName,
            coordinator: coordinator
        )
    }

    private func string(_ value: ReaderM1JSONValue?) -> String? {
        guard case .string(let string) = value else { return nil }
        return string
    }
}

extension String {
    var sourceDocumentURL: URL? {
        let input = trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: input),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              let host = components.host, !host.isEmpty, components.user == nil, components.password == nil else { return nil }
        return components.url
    }
}
