import Foundation
import ReaderCoreBridge

public enum M4BackupFailure: Error, Sendable, Equatable, LocalizedError {
    case invalidEnvelope
    case invalidInspection
    case packageHashMismatch
    case previewMismatch
    case packageTooLarge
    case contentTooLarge
    case journalConflict
    case missingPackage
    case unexpectedOriginal(bookId: String)
    case originalLengthMismatch(bookId: String)
    case originalHashMismatch(bookId: String)
    case originalFormatUnsupported(bookId: String)
    case originalStagingMissing(bookId: String)
    case parentHistorical
    case resourceBindingChanged(bookId: String)
    case resourceChecksumMismatch(bookId: String)
    case resourceRolledBack(bookId: String)
    case resourceFinalizeUnconfirmed(bookId: String)
    case physicalRollbackResultInvalid
    case rollbackAuthorizationRequired
    case rollbackLiveDatabaseChanged
    case originalPublicationFailed(bookId: String)

    public var errorDescription: String? {
        switch self {
        case .invalidEnvelope:
            return "备份包信封或格式校验失败。"
        case .invalidInspection:
            return "备份包清单与 Core 校验结果不一致。"
        case .packageHashMismatch:
            return "备份包内容的 SHA-256 校验失败。"
        case .previewMismatch:
            return "所选备份包在预览后已发生变化，未执行恢复，请重新预览。"
        case .packageTooLarge:
            return "备份包响应超过允许大小。"
        case .contentTooLarge:
            return "备份包内容超过允许大小。"
        case .journalConflict:
            return "存在未收口的恢复操作，请先继续或完成该操作。"
        case .missingPackage:
            return "恢复所需的缓存备份包不存在。"
        case .unexpectedOriginal(let bookId):
            return "为书籍 \(bookId) 提供了不需要或无法匹配的原书文件。"
        case .originalLengthMismatch(let bookId):
            return "书籍 \(bookId) 的原书文件长度与清单不一致。"
        case .originalHashMismatch(let bookId):
            return "书籍 \(bookId) 的原书文件 SHA-256 与清单不一致。"
        case .originalFormatUnsupported(let bookId):
            return "书籍 \(bookId) 的原书描述格式不受支持。"
        case .originalStagingMissing(let bookId):
            return "书籍 \(bookId) 的暂存原书文件缺失，请重新选择。"
        case .parentHistorical:
            return "该恢复操作的父提交已不是当前书库状态。"
        case .resourceBindingChanged(let bookId):
            return "书籍 \(bookId) 的原书恢复绑定或校验和发生变化。"
        case .resourceChecksumMismatch(let bookId):
            return "书籍 \(bookId) 的原书校验和与恢复目标不一致。"
        case .resourceRolledBack(let bookId):
            return "书籍 \(bookId) 的原书恢复已回滚，未完成提交。"
        case .resourceFinalizeUnconfirmed(let bookId):
            return "书籍 \(bookId) 的原书恢复未能确认最终状态。"
        case .physicalRollbackResultInvalid:
            return "物理回滚回执未确认 restored=true，或备份身份不匹配。"
        case .rollbackAuthorizationRequired:
            return "缺少实时书库身份或写入代次绑定，拒绝自动回滚。"
        case .rollbackLiveDatabaseChanged:
            return "备份后书库已发生新的写入或身份变化，已拒绝覆盖回滚。"
        case .originalPublicationFailed(let bookId):
            return "书籍 \(bookId) 的原书文件发布到共享原件目录失败。"
        }
    }
}

public struct M4BackupPackagePreview: Sendable {
    public let inspection: M4LibraryPackageInspectData
    public let originals: [LibraryBackupLocalOriginal]

    public init(
        inspection: M4LibraryPackageInspectData,
        originals: [LibraryBackupLocalOriginal]
    ) {
        self.inspection = inspection
        self.originals = originals
    }
}

public struct M4BackupOriginalInventory: Sendable, Equatable {
    public let packageSha256: String
    public let originals: [LibraryBackupLocalOriginal]

    public init(packageSha256: String, originals: [LibraryBackupLocalOriginal]) {
        self.packageSha256 = packageSha256
        self.originals = originals
    }
}

public struct M4BackupRollbackFailure: Error, Sendable, LocalizedError {
    public let originalError: String
    public let rollbackError: String

    public init(originalError: String, rollbackError: String) {
        self.originalError = originalError
        self.rollbackError = rollbackError
    }

    public var errorDescription: String? {
        "Restore failed: \(originalError). Physical rollback also failed: \(rollbackError)"
    }
}

public struct M4BackupReconciliationFailure: Error, Sendable, LocalizedError {
    public let originalError: String
    public let reconciliationError: String

    public init(originalError: String, reconciliationError: String) {
        self.originalError = originalError
        self.reconciliationError = reconciliationError
    }

    public var errorDescription: String? {
        "Restore failed: \(originalError). Core status could not be reconciled: \(reconciliationError)"
    }
}

public struct M4RestoreRolledBack: Error, Sendable, LocalizedError {
    public let originalError: String

    public init(originalError: String) {
        self.originalError = originalError
    }

    public var errorDescription: String? {
        "Restore failed and the verified physical rollback completed: \(originalError)"
    }
}

public struct M4RestoreFailedWithoutRollback: Error, Sendable, LocalizedError {
    public let originalError: String

    public init(originalError: String) {
        self.originalError = originalError
    }

    public var errorDescription: String? {
        "Restore failed without modifying the live database via physical rollback: \(originalError)"
    }
}

public enum LibraryBackupOriginalState: String, Codable, Sendable {
    case verified
    case unincluded
    case missingDescriptor
    case missing
    case unavailable
    case invalid
}

public struct LibraryBackupOriginalDescriptor: Codable, Sendable, Equatable {
    public let schemaVersion: Int64
    public let provenance: String
    public let bookId: String
    public let sha256: String
    public let byteLength: Int64
    public let sourceFormat: String
    public let fileName: String?

    init(_ original: M4LocalBookOriginalData) {
        schemaVersion = original.schemaVersion
        provenance = original.provenance
        bookId = original.bookId
        sha256 = original.sha256
        byteLength = original.byteLength
        sourceFormat = original.sourceFormat
        fileName = original.fileName
    }
}

public struct LibraryBackupVerifiedOriginalBytes: Codable, Sendable, Equatable {
    public let byteLength: Int64
    public let sha256: String

    public init(byteLength: Int64, sha256: String) {
        self.byteLength = byteLength
        self.sha256 = sha256
    }
}

public struct LibraryBackupLocalOriginal: Codable, Sendable, Equatable {
    public let bookId: String
    public let original: LibraryBackupOriginalDescriptor?
    public let state: LibraryBackupOriginalState
    public let verifiedBytes: LibraryBackupVerifiedOriginalBytes?

    init(bookId: String, original: M4LocalBookOriginalData?) {
        self.bookId = bookId
        self.original = original.map(LibraryBackupOriginalDescriptor.init)
        state = original == nil ? .missingDescriptor : .unincluded
        verifiedBytes = nil
    }

    init(
        bookId: String, original: M4LocalBookOriginalData?,
        state: LibraryBackupOriginalState,
        verifiedBytes: LibraryBackupVerifiedOriginalBytes? = nil
    ) {
        self.bookId = bookId
        self.original = original.map(LibraryBackupOriginalDescriptor.init)
        self.state = state
        self.verifiedBytes = verifiedBytes
    }
}

public struct LibraryBackupExportReceipt: Sendable, Equatable {
    public let file: URL
    public let packageSha256: String
    public let byteLength: Int64
    public let identityJSON: String
    public let localOriginals: [LibraryBackupLocalOriginal]

    public var unincludedOriginalCount: Int {
        localOriginals.count { $0.state == .unincluded }
    }

    public var missingDescriptorCount: Int {
        localOriginals.count { $0.state == .missingDescriptor }
    }

    public var verifiedOriginalCount: Int {
        localOriginals.count { $0.state == .verified }
    }

    public var missingOriginalCount: Int {
        localOriginals.count { $0.state == .missing }
    }

    public var unavailableOriginalCount: Int {
        localOriginals.count { $0.state == .unavailable }
    }

    public var invalidOriginalCount: Int {
        localOriginals.count { $0.state == .invalid }
    }

    public var verifiedOriginalByteLength: Int64 {
        localOriginals.reduce(0) {
            $0 + ($1.verifiedBytes?.byteLength ?? 0)
        }
    }
}

public struct LibraryRestoreOriginal: Sendable {
    public let bookId: String
    public let file: URL

    public init(bookId: String, file: URL) {
        self.bookId = bookId
        self.file = file
    }
}

public enum LibraryRestoreResourceStatus: String, Sendable {
    case finalized
    case unincluded
    case missingDescriptor
    case unavailableTarget
    case rolledBack
}

public enum LibraryRestoreReceiptStatus: String, Sendable {
    case committedCurrent
    case committedHistorical

    init(_ status: M4LibraryPackageRestoreApplyDataStatus) {
        switch status {
        case .committedCurrent:
            self = .committedCurrent
        case .committedHistorical:
            self = .committedHistorical
        }
    }
}

public struct LibraryRestoreResourceReceipt: Sendable, Equatable {
    public let bookId: String
    public let status: LibraryRestoreResourceStatus
    public let childOperationId: String?

    public init(bookId: String, status: LibraryRestoreResourceStatus,
                childOperationId: String?) {
        self.bookId = bookId
        self.status = status
        self.childOperationId = childOperationId
    }
}

public struct LibraryRestoreReceipt: Sendable, Equatable {
    public let operationId: String
    public let packageSha256: String
    public let status: LibraryRestoreReceiptStatus
    public let rollbackBackupId: String?
    public let resources: [LibraryRestoreResourceReceipt]

    public var finalizedResourceCount: Int {
        resources.count { $0.status == .finalized }
    }

    public var unavailableResourceCount: Int {
        resources.count { $0.status != .finalized }
    }
}

public enum M4PhysicalRollbackValidation {
    @discardableResult
    public static func requireSuccess(
        _ result: M4RuntimeStorageBackupRestoreData, backupId: String,
        expectedSha256: String
    ) throws -> M4RuntimeStorageBackupRestoreData {
        guard result.restored,
              result.backupId == backupId,
              result.sha256 == expectedSha256,
              isSupportedFormat(result.format, version: result.schemaUserVersion) else {
            throw M4BackupFailure.physicalRollbackResultInvalid
        }
        return result
    }

    private static func isSupportedFormat(
        _ format: M4RuntimeStorageBackupRestoreDataFormat,
        version: M4RuntimeStorageBackupRestoreDataSchemaUserVersion
    ) -> Bool {
        switch (format, version) {
        case (.library47, .v47),
             (.library48, .v48),
             (.library49, .v49),
             (.library50, .v50):
            return true
        default:
            return false
        }
    }
}
