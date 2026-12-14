import ReaderDesign
import ReaderHost
import SwiftUI
import UniformTypeIdentifiers

struct M4BackupOriginalSelection: Equatable {
    private(set) var files: [String: URL] = [:]

    mutating func select(_ file: URL, for bookId: String) {
        files[bookId] = file
    }

    mutating func remove(bookId: String) {
        files.removeValue(forKey: bookId)
    }

    func file(for bookId: String) -> URL? {
        files[bookId]
    }

    func originals() -> [LibraryRestoreOriginal] {
        files.keys.sorted().compactMap { bookId in
            files[bookId].map { LibraryRestoreOriginal(bookId: bookId, file: $0) }
        }
    }
}

struct M4BackupPackageBindingState: Equatable {
    var selectedPackage: URL?
    var preview: M4BackupPreviewUiState?
    var originals: [LibraryBackupLocalOriginal] = []
    var selection = M4BackupOriginalSelection()
    var restoreReceipt: LibraryRestoreReceipt?
    var pendingOperation: String?
    var pendingDecision: M4RollbackRecoveryPending?
    var pendingConfirmationGeneration: Int?
    private(set) var confirmationGeneration = 0

    var canRestore: Bool {
        selectedPackage != nil && preview != nil
    }

    var hasPendingOperation: Bool {
        pendingOperation != nil
    }

    mutating func selectPackage(_ url: URL?) {
        selectedPackage = url
        clearPreview()
        restoreReceipt = nil
    }

    mutating func beginInspect() {
        restoreReceipt = nil
    }

    mutating func applyInspection(_ loaded: M4BackupPackagePreview) {
        preview = M4BackupPreviewUiState(
            packageSha256: loaded.inspection.packageSha256,
            bookCount: loaded.inspection.counts.books,
            shelfCount: loaded.inspection.counts.shelfEntries
        )
        originals = loaded.originals
        selection = M4BackupOriginalSelection()
        restoreReceipt = nil
    }

    mutating func failInspect() {
        clearPreview()
    }

    mutating func applyRestore(_ receipt: LibraryRestoreReceipt) {
        restoreReceipt = receipt
    }

    mutating func failRestore(_ error: Error) {
        if let failure = error as? M4BackupFailure,
           failure == .previewMismatch || failure == .packageHashMismatch {
            clearPreview()
        }
        restoreReceipt = nil
    }

    mutating func clearPreview() {
        preview = nil
        originals = []
        selection = M4BackupOriginalSelection()
    }

    mutating func applyReconciliation(
        _ outcome: M4RollbackRecoveryOutcome,
        pendingOperation: String?
    ) {
        self.pendingOperation = pendingOperation
        pendingConfirmationGeneration = nil
        switch outcome {
        case .none:
            if pendingDecision?.reason != .liveDatabaseChanged {
                pendingDecision = nil
            }
        case .rolledBack:
            pendingDecision = nil
            restoreReceipt = nil
        case .pendingDecision(let pending):
            pendingDecision = pending
        }
    }

    mutating func failReconciliation(pendingOperation: String?) {
        self.pendingOperation = pendingOperation
        pendingConfirmationGeneration = nil
    }

    mutating func beginExplicitRollbackConfirmation() -> Int? {
        guard let pendingDecision, pendingDecision.canExplicitRollback else {
            return nil
        }
        confirmationGeneration += 1
        pendingConfirmationGeneration = confirmationGeneration
        return confirmationGeneration
    }

    mutating func cancelExplicitRollbackConfirmation() {
        pendingConfirmationGeneration = nil
    }

    mutating func consumeExplicitRollbackConfirmation(generation: Int) -> Bool {
        guard pendingConfirmationGeneration == generation,
              let pendingDecision,
              pendingDecision.canExplicitRollback else {
            return false
        }
        pendingConfirmationGeneration = nil
        return true
    }

    mutating func applyExplicitRollback(
        _ result: M4ExplicitRollbackResult,
        pendingOperation: String?
    ) {
        self.pendingOperation = pendingOperation
        pendingConfirmationGeneration = nil
        switch result {
        case .rolledBack:
            pendingDecision = nil
            restoreReceipt = nil
        case .staleLiveDatabase(let pending):
            pendingDecision = pending
        }
    }

    mutating func applyAbandonPendingRollback(
        _ outcome: M4RollbackRecoveryOutcome,
        pendingOperation: String?
    ) {
        self.pendingOperation = pendingOperation
        pendingConfirmationGeneration = nil
        switch outcome {
        case .none, .rolledBack:
            pendingDecision = nil
            restoreReceipt = nil
        case .pendingDecision(let pending):
            pendingDecision = pending
        }
    }

    func pageState(
        exported: LibraryBackupExportReceipt?,
        message: String?,
        isBusy: Bool
    ) -> M4BackupSettingsPageUiState {
        M4BackupSettingsPageUiState(
            packageName: selectedPackage?.lastPathComponent,
            exported: exported.map {
                M4BackupExportUiState(
                    packageSha256: $0.packageSha256,
                    verifiedOriginalCount: $0.verifiedOriginalCount,
                    verifiedOriginalByteLength: $0.verifiedOriginalByteLength,
                    missingOriginalCount: $0.missingOriginalCount,
                    unavailableOriginalCount: $0.unavailableOriginalCount,
                    invalidOriginalCount: $0.invalidOriginalCount,
                    missingDescriptorCount: $0.missingDescriptorCount
                )
            },
            preview: preview,
            originals: originals.map {
                M4BackupOriginalUiState(
                    bookId: $0.bookId,
                    fileName: $0.original?.fileName,
                    sourceFormat: $0.original?.sourceFormat,
                    byteLength: $0.original?.byteLength,
                    sha256: $0.original?.sha256,
                    state: M4BackupOriginalStateUiState(rawValue: $0.state.rawValue)
                        ?? .invalid,
                    verifiedByteLength: $0.verifiedBytes?.byteLength,
                    verifiedSha256: $0.verifiedBytes?.sha256,
                    selectedFileName: selection.file(for: $0.bookId)?.lastPathComponent
                )
            },
            restoreReceipt: restoreReceipt.map {
                M4BackupRestoreReceiptUiState(
                    status: Self.receiptLabel($0.status),
                    finalizedCount: $0.finalizedResourceCount,
                    unavailableCount: $0.unavailableResourceCount,
                    resources: $0.resources.map {
                        M4BackupRestoreResourceUiState(
                            bookId: $0.bookId,
                            status: Self.resourceLabel($0.status)
                        )
                    }
                )
            },
            pendingDecision: pendingDecision.map {
                M4BackupPendingDecisionUiState(
                    reason: M4BackupPendingDecisionReasonUiState(rawValue: $0.reason.rawValue)
                        ?? .dispatchedUnknown,
                    message: $0.message,
                    canExplicitRollback: $0.canExplicitRollback,
                    canKeepCurrentLibrary: $0.canKeepCurrentLibrary
                )
            },
            message: message,
            hasPendingOperation: hasPendingOperation,
            canRestore: canRestore,
            isBusy: isBusy
        )
    }

    private static func receiptLabel(_ status: LibraryRestoreReceiptStatus) -> String {
        switch status {
        case .committedCurrent: return "committedCurrent"
        case .committedHistorical: return "committedHistorical（非当前成功恢复）"
        }
    }

    private static func resourceLabel(_ status: LibraryRestoreResourceStatus) -> String {
        switch status {
        case .finalized: return "finalized（已收口）"
        case .unincluded: return "unincluded（未包含/未选择原书）"
        case .missingDescriptor: return "missingDescriptor（缺少原书描述）"
        case .unavailableTarget: return "unavailableTarget（目标不可用）"
        case .rolledBack: return "rolledBack（已回滚）"
        }
    }
}

struct M4BackupSettingsScreen: View {
    let service: M4BackupService
    @State private var binding = M4BackupPackageBindingState()
    @State private var exported: LibraryBackupExportReceipt?
    @State private var choosingOriginalBook: String?
    @State private var importingOriginal = false
    @State private var message: String?
    @State private var importing = false
    @State private var sharing = false
    @State private var confirmation: ReaderConfirmation?
    @State private var busy = false

    var body: some View {
        M4BackupSettingsPage(state: pageState, send: handle)
        .navigationTitle("本地备份")
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: [.data, .json],
            allowsMultipleSelection: false
        ) { result in
            guard !busy else { return }
            if case .success(let urls) = result {
                binding.selectPackage(urls.first)
            }
        }
        .fileImporter(
            isPresented: $importingOriginal,
            allowedContentTypes: [.data, .text, .pdf, .epub],
            allowsMultipleSelection: false
        ) { result in
            defer { choosingOriginalBook = nil }
            guard !busy else { return }
            guard case .success(let urls) = result, let file = urls.first,
                  let bookId = choosingOriginalBook else { return }
            binding.selection.select(file, for: bookId)
            message = "已为 \(bookId) 选择原书文件，恢复时会校验长度与 SHA-256。"
        }
        .sheet(isPresented: $sharing) {
            if let file = exported?.file { ReaderSystemShareSheet(file: file) }
        }
        .readerConfirmation($confirmation) { expected in
            guard !busy,
                  binding.consumeExplicitRollbackConfirmation(generation: expected) else {
                return
            }
            confirmation = nil
            busy = true
            Task {
                defer { busy = false }
                await confirmExplicitRollback()
            }
        }
        .onChange(of: confirmation) { _, next in
            if next == nil {
                binding.cancelExplicitRollbackConfirmation()
            }
        }
        .task {
            guard !busy else { return }
            busy = true
            defer { busy = false }
            await reconcilePendingState(preserveMessage: false)
        }
    }

    private var pageState: M4BackupSettingsPageUiState {
        binding.pageState(exported: exported, message: message, isBusy: busy)
    }

    private func handle(_ intent: M4BackupSettingsPageIntent) {
        switch intent {
        case .refresh:
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                await reconcilePendingState(preserveMessage: false)
            }
        case .export(let password):
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                await export(password)
            }
        case .choosePackage:
            guard !busy else { return }
            importing = true
        case .inspect(let password):
            guard !busy, let selectedPackage = binding.selectedPackage else { return }
            busy = true
            Task {
                defer { busy = false }
                await inspect(selectedPackage, password: password)
            }
        case .restore(let password):
            guard !busy,
                  let selectedPackage = binding.selectedPackage,
                  let preview = binding.preview else { return }
            busy = true
            Task {
                defer { busy = false }
                await restore(
                    selectedPackage,
                    password: password,
                    expectedPackageSha256: preview.packageSha256
                )
            }
        case .resume(let password):
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                await resume(password: password)
            }
        case .requestExplicitRollback:
            guard !busy,
                  let generation = binding.beginExplicitRollbackConfirmation() else { return }
            confirmation = ReaderConfirmation(
                title: "确认重新观察并回滚",
                message: "系统将重新观察当前书库并回滚到备份点，备份之后的更改将被丢弃。",
                confirmTitle: "丢弃更改并回滚",
                generation: generation,
                isDestructive: true,
                confirmAccessibilityIdentifier: "m4-backup-confirm-explicit-rollback"
            )
        case .keepCurrentLibrary:
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                await keepCurrentLibrary()
            }
        case .share:
            guard !busy else { return }
            sharing = true
        case .chooseOriginal(let bookId):
            guard !busy else { return }
            choosingOriginalBook = bookId
            importingOriginal = true
        case .removeOriginal(let bookId):
            guard !busy else { return }
            binding.selection.remove(bookId: bookId)
        }
    }

    private func reconcilePendingState(preserveMessage: Bool) async {
        do {
            let outcome = try await service.reconcilePendingRollback()
            let pendingOp = try? await service.pendingJournal()
            binding.applyReconciliation(outcome, pendingOperation: pendingOp)
            confirmation = nil
            if !preserveMessage {
                message = outcomeMessage(outcome, pendingOperation: pendingOp)
            }
        } catch {
            let pendingOp = try? await service.pendingJournal()
            binding.failReconciliation(pendingOperation: pendingOp)
            if !preserveMessage {
                message = "核对回滚状态失败：\(describe(error))"
            }
        }
    }

    private func outcomeMessage(
        _ outcome: M4RollbackRecoveryOutcome,
        pendingOperation: String?,
        keepLibraryOnNone: Bool = false
    ) -> String? {
        switch outcome {
        case .none:
            if keepLibraryOnNone {
                return "已保留当前书库并清理阻塞记录，物理备份仍保留。"
            }
            if let decision = binding.pendingDecision, decision.reason == .liveDatabaseChanged {
                return decision.message
            }
            return pendingOperation == nil
                ? nil
                : "检测到一项未收口的恢复操作，请输入原密码后继续。"
        case .rolledBack:
            return "已核对上次物理回滚已完成，书库已恢复到备份点。"
        case .pendingDecision(let pending):
            return pending.message
        }
    }

    private func handleFailure(_ error: Error, prefix: String) async {
        await reconcilePendingState(preserveMessage: true)
        message = "\(prefix)：\(describe(error))"
    }

    private func export(_ password: String) async {
        do {
            let receipt = try await service.export(password: password)
            exported = receipt
            message = "已生成只读元数据备份：核对本机原件 \(receipt.verifiedOriginalCount) 本，"
                + "缺失 \(receipt.missingOriginalCount) 本，不可读 "
                + "\(receipt.unavailableOriginalCount) 本，无效 "
                + "\(receipt.invalidOriginalCount) 本。原书字节未打入包内。"
        } catch {
            message = "导出失败：\(describe(error))"
        }
    }

    private func inspect(_ package: URL, password: String) async {
        binding.beginInspect()
        do {
            let loaded = try await service.inspectPackage(package: package, password: password)
            binding.applyInspection(loaded)
            message = "清单校验通过，可继续恢复。"
        } catch {
            binding.failInspect()
            message = "备份包校验失败，原书库未改变：\(describe(error))"
        }
    }

    private func restore(
        _ package: URL,
        password: String,
        expectedPackageSha256: String
    ) async {
        do {
            let receipt = try await service.restore(
                package: package,
                password: password,
                expectedPackageSha256: expectedPackageSha256,
                originals: binding.selection.originals()
            )
            binding.applyRestore(receipt)
            await reconcilePendingState(preserveMessage: true)
            message = receipt.status == .committedCurrent
                ? "恢复已提交；逐本原书状态见回执。"
                : "恢复已提交为历史状态，需要冷启核对。"
        } catch {
            binding.failRestore(error)
            await handleFailure(error, prefix: "恢复失败")
        }
    }

    private func resume(password: String) async {
        do {
            let receipt = try await service.resumePending(password: password)
            binding.restoreReceipt = receipt
            await reconcilePendingState(preserveMessage: true)
            message = receipt == nil ? "没有需要继续的恢复操作。" : "未收口恢复已继续并完成核对。"
        } catch {
            await handleFailure(error, prefix: "继续恢复失败")
        }
    }

    private func confirmExplicitRollback() async {
        do {
            let proof = try await service.observeLiveDatabase()
            let result = try await service.attemptExplicitRollback(expectedLiveDatabase: proof)
            let pendingOp = try? await service.pendingJournal()
            binding.applyExplicitRollback(result, pendingOperation: pendingOp)
            confirmation = nil
            switch result {
            case .rolledBack(let receipt):
                message = "物理回滚已完成，书库已恢复到备份点（\(receipt.backupId)）。"
            case .staleLiveDatabase(let pending):
                message = pending.message
            }
        } catch {
            await handleFailure(error, prefix: "执行物理回滚失败")
        }
    }

    private func keepCurrentLibrary() async {
        do {
            let outcome = try await service.abandonPendingRollback()
            let pendingOp = try? await service.pendingJournal()
            binding.applyAbandonPendingRollback(outcome, pendingOperation: pendingOp)
            confirmation = nil
            message = outcomeMessage(outcome, pendingOperation: pendingOp, keepLibraryOnNone: true)
        } catch {
            await handleFailure(error, prefix: "保留当前书库失败")
        }
    }

    private func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return String(describing: error)
    }
}
