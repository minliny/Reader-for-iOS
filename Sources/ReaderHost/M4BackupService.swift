import CryptoKit
import Foundation
import ReaderCoreBridge

public actor M4BackupService {
    private struct ExportEnvelope: Decodable {
        let schemaVersion: Int
        let scope: String
        let content: String
        let packageSha256: String
        let localOriginals: [ExportLocalOriginal]
    }

    private struct ExportLocalOriginal: Decodable {
        let bookId: String
        let original: M4LocalBookOriginalData?
    }

    private struct InspectLocalOriginal: Decodable {
        let bookId: String
        let original: M4LocalBookOriginalData?
    }

    private struct PackageHeader: Decodable {
        let format: String
        let formatVersion: Int
    }

    let dataDirectory: URL
    let runtime: CoreRuntimeActor
    let cacheDirectory: URL
    let originalCacheDirectory: URL
    let journalURL: URL
    let retainedOriginalsDirectory: URL
    let retainedOriginalDirectories: [URL]
    let liveDatabaseObserver: @Sendable (URL) throws -> M4LiveDatabaseProof
    private var operationInFlight = false
    private static let maximumResponseBytes = 28 * 1024 * 1024
    private static let maximumPackageBytes = 24 * 1024 * 1024
    private static let maximumRetainedOriginalBytes: Int64 = 64 * 1024 * 1024

    public init(
        dataDirectory: URL, runtime: CoreRuntimeActor,
        retainedOriginalsDirectory: URL? = nil,
        retainedOriginalDirectories: [URL]? = nil,
        liveDatabaseObserver: @escaping @Sendable (URL) throws -> M4LiveDatabaseProof = M4LiveDatabaseObserver.observe
    ) {
        self.dataDirectory = dataDirectory
        self.runtime = runtime
        cacheDirectory = dataDirectory.appendingPathComponent("m4-backups", isDirectory: true)
        originalCacheDirectory = cacheDirectory.appendingPathComponent("originals", isDirectory: true)
        journalURL = dataDirectory.appendingPathComponent("m4-restore-journal.json")
        let canonicalOriginals = retainedOriginalsDirectory
            ?? dataDirectory.deletingLastPathComponent().appendingPathComponent("Assets/originals", isDirectory: true)
        self.retainedOriginalsDirectory = canonicalOriginals
        let fallbackDirectories = retainedOriginalDirectories
            ?? Self.defaultRetainedOriginalDirectories(for: dataDirectory)
        var seen = Set<String>()
        var ordered: [URL] = []
        for directory in [canonicalOriginals] + fallbackDirectories {
            let standardized = directory.standardizedFileURL
            if seen.insert(standardized.path).inserted {
                ordered.append(directory)
            }
        }
        self.retainedOriginalDirectories = ordered
        self.liveDatabaseObserver = liveDatabaseObserver
    }

    public func export(password: String) async throws -> LibraryBackupExportReceipt {
        let directory = dataDirectory
        let envelopeData = try await Task.detached {
            try CoreFileABI.exportLibraryReadOnly(directory, password: password)
        }.value
        guard envelopeData.count <= Self.maximumResponseBytes else {
            throw M4BackupFailure.packageTooLarge
        }
        let envelope = try JSONDecoder().decode(ExportEnvelope.self, from: envelopeData)
        guard envelope.schemaVersion == 1, envelope.scope == "coreLibraryMetadata",
              !envelope.content.isEmpty,
              envelope.content.utf8.count <= Self.maximumPackageBytes else {
            throw M4BackupFailure.invalidEnvelope
        }
        let header = try JSONDecoder().decode(
            PackageHeader.self, from: Data(envelope.content.utf8)
        )
        guard header.format == "reader.library.package", header.formatVersion == 2,
              Self.isSHA256(envelope.packageSha256) else {
            throw M4BackupFailure.invalidEnvelope
        }
        let digest = Self.sha256(envelope.content)
        guard digest == envelope.packageSha256 else {
            throw M4BackupFailure.packageHashMismatch
        }
        let identity = try await Task.detached {
            try CoreFileABI.libraryBackupIdentity(directory)
        }.value
        let file = try cachePackage(envelope.content, sha256: digest)
        let localOriginals = try verifyExportOriginals(envelope.localOriginals)
        return LibraryBackupExportReceipt(
            file: file,
            packageSha256: digest,
            byteLength: Int64(envelope.content.utf8.count),
            identityJSON: identity,
            localOriginals: localOriginals
        )
    }

    public func inspect(
        package: URL, password: String, includeLocalOriginals: Bool = true
    ) async throws -> M4LibraryPackageInspectData {
        let content = try readPackage(package)
        return try await inspectContent(
            content, password: password,
            includeLocalOriginals: includeLocalOriginals
        )
    }

    public func inspectPackage(package: URL, password: String) async throws -> M4BackupPackagePreview {
        let content = try readPackage(package)
        let inspection = try await inspectContent(content, password: password, includeLocalOriginals: true)
        return M4BackupPackagePreview(inspection: inspection, originals: try inspectionOriginals(inspection))
    }

    public func inspectOriginals(package: URL, password: String) async throws -> M4BackupOriginalInventory {
        let preview = try await inspectPackage(package: package, password: password)
        return M4BackupOriginalInventory(packageSha256: preview.inspection.packageSha256, originals: preview.originals)
    }

    public func restore(
        package: URL, password: String, expectedPackageSha256: String,
        originals: [LibraryRestoreOriginal] = [], quarantineRestoredRules: Bool = true
    ) async throws -> LibraryRestoreReceipt {
        try await restoreVerified(
            package: package, password: password, expectedPackageSha256: expectedPackageSha256,
            originals: originals, quarantineRestoredRules: quarantineRestoredRules
        )
    }

    func restore(
        package: URL, password: String, originals: [LibraryRestoreOriginal] = [],
        quarantineRestoredRules: Bool = true
    ) async throws -> LibraryRestoreReceipt {
        try await restoreVerified(
            package: package, password: password, expectedPackageSha256: nil,
            originals: originals, quarantineRestoredRules: quarantineRestoredRules
        )
    }

    private func restoreVerified(
        package: URL, password: String, expectedPackageSha256: String?,
        originals: [LibraryRestoreOriginal], quarantineRestoredRules: Bool
    ) async throws -> LibraryRestoreReceipt {
        guard !operationInFlight else { throw M4BackupFailure.journalConflict }
        operationInFlight = true
        defer { operationInFlight = false }
        if let existing = try readJournal(), existing.requiresResume {
            throw M4BackupFailure.journalConflict
        }
        let content = try readPackage(package)
        let packageSha256 = Self.sha256(content)
        if let expectedPackageSha256 {
            guard Self.isSHA256(expectedPackageSha256), packageSha256 == expectedPackageSha256 else {
                throw M4BackupFailure.previewMismatch
            }
        }
        let inspection = try await inspectContent(content, password: password, includeLocalOriginals: true)
        let resources = try await prepareResources(
            inspection: inspection, supplied: originals
        )
        let cachedPackage = try cachePackage(content, sha256: packageSha256)
        guard FileManager.default.fileExists(atPath: cachedPackage.path) else {
            throw M4BackupFailure.missingPackage
        }
        let rollback = try await runtime.request(
            ReaderM4.runtimeStorageBackupCreate,
            M4RuntimeStorageBackupCreateParams()
        ).value
        guard Self.isBackupId(rollback.backupId),
              Self.isSHA256(rollback.sha256),
              Self.isSupportedBackupFormat(
                  rollback.format, version: rollback.schemaUserVersion
              ) else {
            throw M4BackupFailure.invalidEnvelope
        }
        let liveDatabase = try await observeLiveDatabase()
        let operationId = quarantineRestoredRules
            ? "quarantined-v1-\(UUID().uuidString.lowercased())"
            : UUID().uuidString.lowercased()
        let journal = M4RestoreJournal(
            schemaVersion: M4RestoreJournal.currentSchemaVersion,
            operationId: operationId,
            packageSha256: packageSha256,
            bundleSha256: packageSha256,
            rollbackBackupId: rollback.backupId,
            rollbackSha256: rollback.sha256,
            quarantineRestoredRules: quarantineRestoredRules,
            parentPhase: .prepared,
            failure: nil,
            resources: resources,
            rollbackLiveDatabase: liveDatabase
        )
        try writeJournal(journal)
        return try await continueRestore(
            journal: journal, content: content, password: password
        )
    }

    public func resumePending(password: String) async throws -> LibraryRestoreReceipt? {
        guard !operationInFlight else {
            throw M4BackupFailure.journalConflict
        }
        operationInFlight = true
        defer { operationInFlight = false }
        guard let journal = try readJournal(), journal.requiresResume else {
            return nil
        }
        let package = cacheDirectory.appendingPathComponent(
            journal.packageSha256 + ".readerbackup"
        )
        let content = try readPackage(package)
        guard Self.sha256(content) == journal.packageSha256 else {
            throw M4BackupFailure.packageHashMismatch
        }
        return try await continueRestore(
            journal: journal, content: content, password: password
        )
    }

    public func observeLiveDatabase() async throws -> M4LiveDatabaseProof {
        let directory = dataDirectory
        let observer = liveDatabaseObserver
        return try await Task.detached {
            try observer(directory)
        }.value
    }

    public func rollbackExplicit(
        expectedLiveDatabase: M4LiveDatabaseProof
    ) async throws -> M4PhysicalRollbackReceipt {
        guard !operationInFlight else {
            throw M4BackupFailure.journalConflict
        }
        operationInFlight = true
        defer { operationInFlight = false }
        guard var journal = try readJournal() else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        guard journal.parentPhase == .prepared
            || journal.parentPhase == .failed
            || journal.parentPhase == .reconcileRequired else {
            throw journal.rollbackLiveDatabase == nil
                ? M4BackupFailure.rollbackAuthorizationRequired
                : M4BackupFailure.parentHistorical
        }
        guard let bound = journal.rollbackLiveDatabase else {
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
        guard bound == expectedLiveDatabase else {
            throw M4BackupFailure.rollbackLiveDatabaseChanged
        }
        let observedLiveDatabase = try await observeLiveDatabase()
        guard observedLiveDatabase == bound else {
            throw M4BackupFailure.rollbackLiveDatabaseChanged
        }
        let observedParent = try await parentStatus(journal)
        guard observedParent.status == .missing else {
            throw M4BackupFailure.parentHistorical
        }
        let result = try await runtime.request(
            ReaderM4.runtimeStorageBackupRestore, .init(
                backupId: journal.rollbackBackupId,
                expectedSha256: journal.rollbackSha256
            )
        ).value
        try M4PhysicalRollbackValidation.requireSuccess(
            result,
            backupId: journal.rollbackBackupId,
            expectedSha256: journal.rollbackSha256
        )
        journal.parentPhase = .rolledBack
        journal.failure?.recovery = nil
        try writeJournal(journal)
        return M4PhysicalRollbackReceipt(
            backupId: result.backupId,
            sha256: result.sha256,
            revokedResourceGrants: result.revokedResourceGrants,
            resourceEvidenceRequiringValidation: result.resourceEvidenceRequiringValidation
        )
    }

    public func pendingJournal() throws -> String? {
        guard let journal = try readJournal(), journal.requiresResume else {
            return nil
        }
        return journal.operationId
    }

    func inspectContent(
        _ content: String, password: String, includeLocalOriginals: Bool
    ) async throws -> M4LibraryPackageInspectData {
        let data = try await runtime.request(ReaderM4.libraryPackageInspect, .init(
            includeLocalOriginals: includeLocalOriginals,
            includeSourceLibraryId: true,
            content: content,
            password: password
        )).value
        guard data.format == "reader.library.package", data.version == 2,
              data.packageSha256 == Self.sha256(content),
              data.byteLength == Int64(content.utf8.count),
              data.scope == "coreLibraryMetadata",
              !data.resourcesIncluded else {
            throw M4BackupFailure.invalidInspection
        }
        return data
    }

    func prepareResources(
        inspection: M4LibraryPackageInspectData,
        supplied: [LibraryRestoreOriginal]
    ) async throws -> [M4RestoreResourceJournal] {
        let rows = try inspectionLocalOriginals(inspection)
        guard rows.count <= M4RestoreJournal.maximumOriginals else {
            throw M4BackupFailure.invalidInspection
        }
        var files: [String: URL] = [:]
        for item in supplied {
            guard files.updateValue(item.file, forKey: item.bookId) == nil else {
                throw M4BackupFailure.unexpectedOriginal(bookId: item.bookId)
            }
        }
        var resources: [M4RestoreResourceJournal] = []
        resources.reserveCapacity(rows.count)
        for row in rows {
            guard let original = row.original else {
                if files.removeValue(forKey: row.bookId) != nil {
                    throw M4BackupFailure.unexpectedOriginal(bookId: row.bookId)
                }
                resources.append(M4RestoreResourceJournal(
                    bookId: row.bookId, original: nil, phase: .unavailable,
                    unavailableReason: .missingDescriptor
                ))
                continue
            }
            try validateOriginal(original, bookId: row.bookId)
            guard let file = files.removeValue(forKey: row.bookId) else {
                resources.append(M4RestoreResourceJournal(
                    bookId: row.bookId, original: original, phase: .unavailable,
                    unavailableReason: .unincluded
                ))
                continue
            }
            try await stageOriginal(file, original: original)
            resources.append(M4RestoreResourceJournal(
                bookId: row.bookId, original: original, phase: .pending,
                unavailableReason: nil
            ))
        }
        if let unexpected = files.keys.sorted().first {
            throw M4BackupFailure.unexpectedOriginal(bookId: unexpected)
        }
        return resources
    }

    func inspectionOriginals(
        _ inspection: M4LibraryPackageInspectData
    ) throws -> [LibraryBackupLocalOriginal] {
        try inspectionLocalOriginals(inspection).map {
            LibraryBackupLocalOriginal(bookId: $0.bookId, original: $0.original)
        }
    }

    private func inspectionLocalOriginals(
        _ inspection: M4LibraryPackageInspectData
    ) throws -> [InspectLocalOriginal] {
        guard let values = inspection.localOriginals else {
            throw M4BackupFailure.invalidInspection
        }
        let encoded = try JSONEncoder().encode(values)
        return try JSONDecoder().decode(
            [InspectLocalOriginal].self, from: encoded
        )
    }

    private func continueRestore(
        journal initial: M4RestoreJournal, content: String, password: String
    ) async throws -> LibraryRestoreReceipt {
        var journal = try await ensureParentCurrent(
            initial, content: content, password: password
        )
        for index in journal.resources.indices {
            guard journal.resources[index].phase == .pending
                || journal.resources[index].phase == .persisted else {
                continue
            }
            journal = try await restoreResource(at: index, journal: journal)
        }
        journal = try await requireFinalCurrentParent(journal)
        let resources = journal.resources.map { resource in
            let childOperationId = resource.original.flatMap { original in
                try? M4ResourceRestoreWire.childOperationId(
                    parentOperationId: journal.operationId,
                    bookId: resource.bookId,
                    originalSha256: original.sha256
                )
            }
            return LibraryRestoreResourceReceipt(
                bookId: resource.bookId,
                status: Self.receiptStatus(resource),
                childOperationId: childOperationId
            )
        }
        return LibraryRestoreReceipt(
            operationId: journal.operationId,
            packageSha256: journal.packageSha256,
            status: .committedCurrent,
            rollbackBackupId: journal.rollbackBackupId,
            resources: resources
        )
    }

    private func ensureParentCurrent(
        _ initial: M4RestoreJournal, content: String, password: String
    ) async throws -> M4RestoreJournal {
        var journal = initial
        if journal.parentPhase == .rollbackRequired {
            journal = try await resolveRollbackRequired(journal)
        }
        switch journal.parentPhase {
        case .committedHistorical, .rolledBack:
            throw M4BackupFailure.parentHistorical
        case .failed, .rollbackBlocked:
            throw M4BackupFailure.journalConflict
        case .committedCurrent:
            return journal
        case .prepared, .reconcileRequired:
            break
        case .rollbackRequired:
            preconditionFailure("rollback-required parent was not reconciled")
        }

        let observed: M4LibraryPackageRestoreStatusData
        do {
            observed = try await parentStatus(journal)
        } catch {
            guard journal.parentPhase == .reconcileRequired else {
                throw error
            }
            throw M4BackupReconciliationFailure(
                originalError: journal.failure?.original ?? "restore failed",
                reconciliationError: Self.describe(error)
            )
        }
        switch observed.status {
        case .committedCurrent:
            journal.parentPhase = .committedCurrent
            try writeJournal(journal)
            return journal
        case .committedHistorical:
            journal.parentPhase = .committedHistorical
            try writeJournal(journal)
            throw M4BackupFailure.parentHistorical
        case .missing:
            if journal.parentPhase == .reconcileRequired {
                let originalError = journal.failure?.original ?? "restore failed"
                journal.parentPhase = .failed
                journal.failure?.recovery = nil
                try writeJournal(journal)
                throw M4RestoreFailedWithoutRollback(originalError: originalError)
            }
            do {
                let result = try await runtime.request(
                    ReaderM4.libraryPackageRestoreApply, .init(
                        operationId: journal.operationId,
                        packageSha256: journal.packageSha256,
                        password: password,
                        content: content,
                        quarantineRestoredRules: journal.quarantineRestoredRules
                    )
                ).value
                guard result.operationId == journal.operationId,
                      result.packageSha256 == journal.packageSha256 else {
                    throw M4BackupFailure.invalidEnvelope
                }
                switch LibraryRestoreReceiptStatus(result.status) {
                case .committedCurrent:
                    journal.parentPhase = .committedCurrent
                    try writeJournal(journal)
                    return journal
                case .committedHistorical:
                    journal.parentPhase = .committedHistorical
                    try writeJournal(journal)
                    throw M4BackupFailure.parentHistorical
                }
            } catch {
                return try await reconcileFailedApply(
                    journal, originalError: error
                )
            }
        }
    }

    private func reconcileFailedApply(
        _ initial: M4RestoreJournal, originalError: Error
    ) async throws -> M4RestoreJournal {
        var journal = initial
        journal.parentPhase = .reconcileRequired
        journal.failure = M4RestoreFailureRecord(
            original: Self.describe(originalError), recovery: nil
        )
        do {
            try writeJournal(journal)
        } catch {
            throw M4BackupReconciliationFailure(
                originalError: Self.describe(originalError),
                reconciliationError: "reconcile-journal write failed: \(Self.describe(error))"
            )
        }
        let observed: M4LibraryPackageRestoreStatusData
        do {
            observed = try await parentStatus(journal)
        } catch {
            journal.failure?.recovery =
                "Core status could not be reconciled: \(Self.describe(error))"
            try? writeJournal(journal)
            throw M4BackupReconciliationFailure(
                originalError: Self.describe(originalError),
                reconciliationError: Self.describe(error)
            )
        }
        switch observed.status {
        case .committedCurrent:
            journal.parentPhase = .committedCurrent
            try writeJournal(journal)
            return journal
        case .committedHistorical:
            journal.parentPhase = .committedHistorical
            try writeJournal(journal)
            throw originalError
        case .missing:
            let description = Self.describe(originalError)
            journal.parentPhase = .failed
            journal.failure?.recovery = nil
            try writeJournal(journal)
            throw M4RestoreFailedWithoutRollback(originalError: description)
        }
    }

    private func resolveRollbackRequired(
        _ initial: M4RestoreJournal
    ) async throws -> M4RestoreJournal {
        var journal = initial
        let observed: M4LibraryPackageRestoreStatusData
        do {
            observed = try await parentStatus(journal)
        } catch {
            journal.failure?.recovery =
                "Core status could not be reconciled: \(Self.describe(error))"
            do {
                try writeJournal(journal)
            } catch {
                throw M4BackupReconciliationFailure(
                    originalError: journal.failure?.original ?? "restore failed",
                    reconciliationError: Self.describe(error)
                )
            }
            throw M4BackupReconciliationFailure(
                originalError: journal.failure?.original ?? "restore failed",
                reconciliationError: Self.describe(error)
            )
        }
        switch observed.status {
        case .committedCurrent:
            journal.parentPhase = .committedCurrent
            try writeJournal(journal)
            return journal
        case .committedHistorical:
            journal.parentPhase = .committedHistorical
            try writeJournal(journal)
            throw M4BackupFailure.parentHistorical
        case .missing:
            journal.parentPhase = .rollbackBlocked
            journal.failure?.recovery =
                "Blocked automatic rollback for legacy journal without live DB proof"
            try writeJournal(journal)
            throw M4BackupFailure.rollbackAuthorizationRequired
        }
    }

    private func requireFinalCurrentParent(
        _ initial: M4RestoreJournal
    ) async throws -> M4RestoreJournal {
        var journal = initial
        let observed = try await parentStatus(journal)
        switch observed.status {
        case .committedCurrent:
            journal.parentPhase = .committedCurrent
            try writeJournal(journal)
            return journal
        case .committedHistorical:
            journal.parentPhase = .committedHistorical
            try writeJournal(journal)
            throw M4BackupFailure.parentHistorical
        case .missing:
            throw M4BackupFailure.invalidInspection
        }
    }

    private func parentStatus(
        _ journal: M4RestoreJournal
    ) async throws -> M4LibraryPackageRestoreStatusData {
        let data = try await runtime.request(
            ReaderM4.libraryPackageRestoreStatus, .init(
                operationId: journal.operationId,
                packageSha256: journal.packageSha256
            )
        ).value
        guard data.operationId == journal.operationId,
              data.packageSha256 == journal.packageSha256 else {
            throw M4BackupFailure.invalidEnvelope
        }
        return data
    }

    private func readPackage(_ url: URL) throws -> String {
        #if os(iOS)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        #endif
        let data = try Data(contentsOf: url, options: [.mappedIfSafe])
        guard data.count <= Self.maximumPackageBytes else {
            throw M4BackupFailure.contentTooLarge
        }
        guard let content = String(data: data, encoding: .utf8),
              !content.isEmpty else {
            throw M4BackupFailure.invalidEnvelope
        }
        return content
    }

    private func cachePackage(_ content: String, sha256: String) throws -> URL {
        try FileManager.default.createDirectory(
            at: cacheDirectory, withIntermediateDirectories: true
        )
        let target = cacheDirectory.appendingPathComponent(
            sha256 + ".readerbackup"
        )
        try Data(content.utf8).write(
            to: target, options: [.atomic, .completeFileProtection]
        )
        return target
    }

    private static func defaultRetainedOriginalDirectories(for dataDirectory: URL) -> [URL] {
        let parent = dataDirectory.deletingLastPathComponent()
        return [
            parent.appendingPathComponent("Assets/originals", isDirectory: true),
            parent.appendingPathComponent("assets/originals", isDirectory: true),
            dataDirectory.appendingPathComponent("Assets/originals", isDirectory: true),
            dataDirectory.appendingPathComponent("assets/originals", isDirectory: true),
        ]
    }

    private func verifyExportOriginals(
        _ rows: [ExportLocalOriginal]
    ) throws -> [LibraryBackupLocalOriginal] {
        guard rows.count <= M4RestoreJournal.maximumOriginals else {
            throw M4BackupFailure.invalidEnvelope
        }
        var bookIds = Set<String>()
        var values: [LibraryBackupLocalOriginal] = []
        values.reserveCapacity(rows.count)
        for row in rows {
            guard !row.bookId.isEmpty,
                  row.bookId.utf8.count <= 8_192,
                  !row.bookId.unicodeScalars.contains(where: {
                      CharacterSet.controlCharacters.contains($0)
                  }),
                  bookIds.insert(row.bookId).inserted else {
                throw M4BackupFailure.invalidEnvelope
            }
            guard let original = row.original else {
                values.append(LibraryBackupLocalOriginal(
                    bookId: row.bookId, original: nil
                ))
                continue
            }
            do {
                try validateOriginal(original, bookId: row.bookId)
            } catch {
                values.append(LibraryBackupLocalOriginal(
                    bookId: row.bookId, original: original, state: .invalid
                ))
                continue
            }
            let observed = inspectRetainedOriginal(original)
            values.append(LibraryBackupLocalOriginal(
                bookId: row.bookId, original: original,
                state: observed.state, verifiedBytes: observed.bytes
            ))
        }
        return values
    }

    private func inspectRetainedOriginal(
        _ original: M4LocalBookOriginalData
    ) -> (
        state: LibraryBackupOriginalState,
        bytes: LibraryBackupVerifiedOriginalBytes?
    ) {
        var sawUnavailable = false
        var sawInvalid = false
        for directory in retainedOriginalDirectories {
            let rawDirectory = directory.standardizedFileURL
            let raw = rawDirectory.appendingPathComponent(
                original.sha256 + ".source"
            )
            guard FileManager.default.fileExists(atPath: raw.path) else {
                continue
            }
            do {
                let resolvedDirectory =
                    rawDirectory.resolvingSymlinksInPath().standardizedFileURL
                let resolved = raw.resolvingSymlinksInPath().standardizedFileURL
                guard resolved.deletingLastPathComponent() == resolvedDirectory else {
                    sawUnavailable = true
                    continue
                }
                let values = try resolved.resourceValues(forKeys: [
                    .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
                ])
                guard values.isSymbolicLink != true,
                      values.isRegularFile == true else {
                    sawUnavailable = true
                    continue
                }
                guard let fileSize = values.fileSize, fileSize >= 0,
                      Int64(fileSize) <= Self.maximumRetainedOriginalBytes else {
                    sawInvalid = true
                    continue
                }
                guard Int64(fileSize) == original.byteLength else {
                    sawInvalid = true
                    continue
                }
                let bytes: Data
                do {
                    bytes = try Data(contentsOf: resolved, options: [.mappedIfSafe])
                } catch {
                    sawUnavailable = true
                    continue
                }
                guard bytes.count == Int(original.byteLength),
                      Self.sha256(bytes) == original.sha256 else {
                    sawInvalid = true
                    continue
                }
                return (
                    .verified,
                    LibraryBackupVerifiedOriginalBytes(
                        byteLength: Int64(bytes.count),
                        sha256: Self.sha256(bytes)
                    )
                )
            } catch {
                sawUnavailable = true
            }
        }
        if sawInvalid {
            return (.invalid, nil)
        }
        if sawUnavailable {
            return (.unavailable, nil)
        }
        return (.missing, nil)
    }

    private static func isSupportedBackupFormat(
        _ format: M4RuntimeStorageBackupCreateDataFormat,
        version: M4RuntimeStorageBackupCreateDataSchemaUserVersion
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
