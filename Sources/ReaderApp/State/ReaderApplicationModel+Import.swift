import Foundation

extension ReaderApplicationModel {
    func importFile(_ url: URL) {
        importFiles([url])
    }

    func importFiles(_ urls: [URL]) {
        guard !importBusy else {
            showFeedback("正在处理其他导入，本次打开的文件尚未导入，请稍后重新打开")
            return
        }
        guard !urls.isEmpty else { return }
        let operation = UUID()
        stopImportAfterCurrent = false
        let items = urls.map { ReaderImportItemPresentation(id: UUID(), filename: $0.lastPathComponent) }
        importOperation = ReaderImportPresentation(id: operation,
            filename: urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) 个文件",
            phase: .importing, message: "正在导入", items: items)
        importResultVisible = true
        updateBackgroundLease()
        // Closing the result cannot cancel an accepted write. Stop only files
        // that have not been dispatched; unknown writes retain the original owner.
        Task {
            for (index, url) in urls.enumerated() {
                guard importOperation?.id == operation else { return }
                if stopImportAfterCurrent {
                    importOperation?.items[index].phase = .skipped
                    importOperation?.items[index].message = "未执行"
                    continue
                }
                importOperation?.items[index].phase = .importing
                importOperation?.items[index].message = "正在导入"
                do {
                    let result = try await service.importBook(at: url)
                    guard importOperation?.id == operation else { return }
                    importOperation?.items[index].phase = .completed
                    importOperation?.items[index].message = result.created ? "已导入书架" : "这本书已在书架中"
                    needsImportCleanup = needsImportCleanup || result.finalizationPending
                } catch {
                    guard importOperation?.id == operation else { return }
                    if case let ReaderLibraryError.operationPending(operationID) = error {
                        importOperation?.items[index].phase = .unresolved
                        importOperation?.items[index].originalOperationID = operationID
                        importOperation?.items[index].message = "原导入结果待核对"
                        stopImportAfterCurrent = true
                    } else {
                        importOperation?.items[index].phase = .failed
                        importOperation?.items[index].message = error.localizedDescription
                    }
                }
            }
            guard importOperation?.id == operation, let completed = importOperation else { return }
            let unresolved = completed.items.contains { $0.phase == .unresolved }
            let success = completed.items.filter { $0.phase == .completed }.count
            let failures = completed.items.filter { $0.phase == .failed }.count
            let skipped = completed.items.filter { $0.phase == .skipped }.count
            importOperation?.phase = unresolved ? .unresolved : success == 0 && failures > 0 ? .failed : .completed
            importOperation?.message = unresolved ? "导入结果仍在确认，请保留文件" :
                urls.count == 1 && success == 1 ? completed.items[0].message :
                "已完成 \(success) 项，失败 \(failures) 项，未执行 \(skipped) 项"
            updateBackgroundLease()
            await reloadLibrary()
        }
    }

    func stopRemainingImports() {
        guard importOperation?.phase == .importing else { return }
        stopImportAfterCurrent = true
        importOperation?.message = "已停止后续文件，当前文件继续处理"
    }

    func reconcileImports() async {
        guard importOperation?.phase != .importing, !reconcilingImports else { return }
        reconcilingImports = true
        defer { reconcilingImports = false }
        // Capture the original ledger projection before recovery can retire a
        // journal. This is display metadata only; Core remains the owner of
        // the operation and its result.
        let pendingBeforeRecovery = try? await service.pendingImports()
        if importOperation == nil, let pendingBeforeRecovery, !pendingBeforeRecovery.isEmpty {
            let items = pendingBeforeRecovery.map { pending in
                ReaderImportItemPresentation(id: UUID(), filename: pending.fileName,
                    originalOperationID: pending.id,
                    phase: pending.requiresReconciliation ? .unresolved : .completed,
                    message: pending.requiresReconciliation ? "原导入结果待核对" : "书籍已保留，等待清理")
            }
            importOperation = ReaderImportPresentation(id: UUID(),
                filename: items.count == 1 ? items[0].filename : "上次导入",
                phase: items.contains(where: { $0.phase == .unresolved }) ? .unresolved : .completed,
                message: items.contains(where: { $0.phase == .unresolved }) ? "导入结果仍在确认，请保留文件" : "书籍已保留，等待清理",
                items: items)
        }
        let recoveryPresentationID = importOperation?.id
        do {
            let pending = try await service.recoverPendingImports()
            guard importOperation?.id == recoveryPresentationID else { return }
            needsImportCleanup = pending.contains(where: { !$0.requiresReconciliation })
            if let unresolved = pending.first(where: \.requiresReconciliation) {
                importOperation = ReaderImportPresentation(id: importOperation?.id ?? UUID(), filename: unresolved.fileName,
                    phase: .unresolved, message: "导入结果仍在确认，请保留文件",
                    items: importOperation?.items ?? [ReaderImportItemPresentation(id: UUID(), filename: unresolved.fileName,
                        originalOperationID: unresolved.id, phase: .unresolved, message: "原导入结果待核对")])
            } else if importOperation?.phase == .unresolved {
                importOperation?.phase = .completed
                importOperation?.message = "原导入操作已核对"
                if let items = importOperation?.items {
                    for index in items.indices where items[index].phase == .unresolved {
                        // No typed rejection was returned and the original
                        // journal is gone: this is the only success path.
                        importOperation?.items[index].phase = .completed
                        importOperation?.items[index].message = "原导入操作已确认"
                    }
                }
            }
        } catch {
            guard importOperation?.id == recoveryPresentationID else { return }
            let pending = try? await service.pendingImports()
            let completions: [ReaderImportRollbackCompletion]
            if let completion = error as? ReaderImportRollbackCompletion {
                completions = [completion]
            } else if let grouped = error as? ReaderImportRollbackCompletions {
                completions = grouped.completions
            } else if let unresolved = pending?.first(where: \.requiresReconciliation) {
                importOperation = ReaderImportPresentation(id: importOperation?.id ?? UUID(), filename: unresolved.fileName,
                    phase: .unresolved, message: "导入结果仍在确认，请保留文件",
                    items: importOperation?.items ?? [ReaderImportItemPresentation(id: UUID(), filename: unresolved.fileName,
                        originalOperationID: unresolved.id, phase: .unresolved, message: "原导入结果待核对")])
                updateBackgroundLease()
                return
            } else {
                // A failed pending read is still unknown. Preserve the last
                // projection and never infer success from missing metadata.
                updateBackgroundLease()
                return
            }
            guard !completions.isEmpty else { updateBackgroundLease(); return }
            var items = importOperation?.items ?? []
            for completion in completions {
                if let index = items.firstIndex(where: { $0.originalOperationID == completion.operationId }) {
                    items[index].phase = .failed
                    items[index].message = "原导入操作未完成"
                } else {
                    let filename = pending?.first(where: { $0.id == completion.operationId })?.fileName
                        ?? pendingBeforeRecovery?.first(where: { $0.id == completion.operationId })?.fileName
                        ?? "原导入操作"
                    items.append(ReaderImportItemPresentation(id: UUID(), filename: filename,
                        originalOperationID: completion.operationId, phase: .failed, message: "原导入操作未完成"))
                }
            }
            importOperation = ReaderImportPresentation(id: importOperation?.id ?? UUID(),
                filename: items.count == 1 ? items[0].filename : "上次导入",
                phase: items.contains(where: { $0.phase == .unresolved }) ? .unresolved : .failed,
                message: "原导入操作未完成，已有书籍已保留。请检查文件后重试。", items: items)
            if let pending, pending.contains(where: { !$0.requiresReconciliation }) {
                needsImportCleanup = true
            }
        }
        updateBackgroundLease()
    }
}
