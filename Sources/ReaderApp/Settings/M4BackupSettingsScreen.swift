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

    var canRestore: Bool {
        selectedPackage != nil && preview != nil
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
    @State private var pendingOperation: String?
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
        .task {
            pendingOperation = try? await service.pendingJournal()
            if pendingOperation != nil {
                message = "检测到一项未收口的恢复操作，请输入原密码后继续。"
            }
        }
    }

    private var pageState: M4BackupSettingsPageUiState {
        M4BackupSettingsPageUiState(
            packageName: binding.selectedPackage?.lastPathComponent,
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
            preview: binding.preview,
            originals: binding.originals.map {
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
                    selectedFileName: binding.selection.file(for: $0.bookId)?.lastPathComponent
                )
            },
            restoreReceipt: binding.restoreReceipt.map {
                M4BackupRestoreReceiptUiState(
                    status: receiptLabel($0.status),
                    finalizedCount: $0.finalizedResourceCount,
                    unavailableCount: $0.unavailableResourceCount,
                    resources: $0.resources.map {
                        M4BackupRestoreResourceUiState(
                            bookId: $0.bookId,
                            status: resourceLabel($0.status)
                        )
                    }
                )
            },
            message: message,
            hasPendingOperation: pendingOperation != nil,
            canRestore: binding.canRestore,
            isBusy: busy
        )
    }

    private func handle(_ intent: M4BackupSettingsPageIntent) {
        switch intent {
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
            pendingOperation = try? await service.pendingJournal()
            message = receipt.status == .committedCurrent
                ? "恢复已提交；逐本原书状态见回执。"
                : "恢复已提交为历史状态，需要冷启核对。"
        } catch {
            binding.failRestore(error)
            pendingOperation = try? await service.pendingJournal()
            message = "恢复失败：\(describe(error))"
        }
    }

    private func resume(password: String) async {
        do {
            let receipt = try await service.resumePending(password: password)
            binding.restoreReceipt = receipt
            message = receipt == nil ? "没有需要继续的恢复操作。" : "未收口恢复已继续并完成核对。"
            pendingOperation = try? await service.pendingJournal()
        } catch {
            pendingOperation = try? await service.pendingJournal()
            message = "继续恢复失败：\(describe(error))"
        }
    }

    private func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription {
            return description
        }
        return String(describing: error)
    }

    private func receiptLabel(_ status: LibraryRestoreReceiptStatus) -> String {
        switch status {
        case .committedCurrent: return "committedCurrent"
        case .committedHistorical: return "committedHistorical（非当前成功恢复）"
        }
    }

    private func resourceLabel(_ status: LibraryRestoreResourceStatus) -> String {
        switch status {
        case .finalized: return "finalized（已收口）"
        case .unincluded: return "unincluded（未包含/未选择原书）"
        case .missingDescriptor: return "missingDescriptor（缺少原书描述）"
        case .unavailableTarget: return "unavailableTarget（目标不可用）"
        case .rolledBack: return "rolledBack（已回滚）"
        }
    }
}
