import Foundation
import ReaderCoreBridge
import ReaderHost
import XCTest
@testable import ReaderApp

private struct SimulatedSequentialSourceEditFailure: Error {}

@MainActor
extension M2BusinessJourneyTests {
    @objc func test05ConditionalSourceEditConflictsAndPreservesRules() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        let input = M2BusinessFixture.Source(suite: "edits", edition: "primary")
        let manager = SourceManagementCoordinator(runtime: runtime, network: network)
        _ = try await m2Import(input, with: manager)
        let original = try await manager.list(.init(sourceId: input.id))
        let source = try XCTUnwrap(original.sources.first)
        let originalRevision = try XCTUnwrap(source.sourceVersion)
        let revisionName = "回环来源修订"
        let staleName = "旧编辑窗口不可覆盖"
        let new = try editParams(source, name: revisionName)
        do {
            _ = try await manager.saveEdit(new, expectedVersion: "invalid")
            XCTFail("Malformed expectedVersion must not reserve an original operation")
        } catch SourceManagementCoordinator.Failure.invalidDraft {
            XCTAssertNil(manager.pendingMutation)
        }
        let applied = try await manager.saveEdit(new, expectedVersion: originalRevision)
        guard case .sourceImport(let receipt) = applied else {
            XCTFail("Conditional source.import should return its applied receipt")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        let exactEdit = try await querySourceEdit(manager, params: new, expectedVersion: originalRevision, binding: receipt.binding)
        guard case .sourceImport(let replay)? = exactEdit else {
            XCTFail("Exact readback did not find original applied source edit")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(receipt.ackFingerprint, replay.ackFingerprint)
        let current = try await manager.list(.init(sourceId: input.id))
        let updated = try XCTUnwrap(current.sources.first)
        let revised = try XCTUnwrap(updated.sourceVersion)
        XCTAssertEqual(updated.name, revisionName)
        XCTAssertNotEqual(revised, originalRevision)
        XCTAssertEqual(updated.bookSource?["ruleSearch"], source.bookSource?["ruleSearch"])
        XCTAssertEqual(updated.bookSource?["ruleContent"], source.bookSource?["ruleContent"])

        let stale = try editParams(source, name: staleName)
        let rejected = try await manager.saveEdit(stale, expectedVersion: originalRevision)
        guard case .rejected(let conflict) = rejected else {
            XCTFail("Stale source edit unexpectedly entered the store")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(conflict.method, .sourceImport)
        XCTAssertEqual(conflict.data.error.code, .invalidParams)
        XCTAssertEqual(conflict.data.error.details?.reason, "sourceVersionConflict")
        let exactConflict = try await querySourceEdit(manager, params: stale,
            expectedVersion: originalRevision, binding: conflict.binding)
        guard case .rejected(let retained)? = exactConflict else {
            XCTFail("Exact query did not replay the original edit rejection")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(retained.ackFingerprint, conflict.ackFingerprint)
        let readback = try await manager.list(.init(sourceId: input.id))
        XCTAssertEqual(readback.sources.first?.sourceVersion, revised)
        XCTAssertEqual(readback.sources.first?.name, revisionName)
        XCTAssertEqual(readback.sources.first?.bookSource, updated.bookSource)
        let search = try SearchCoordinator(runtime: runtime).start(.init(sourceId: input.id, keyword: input.title))
        let checked = try await search.value
        XCTAssertEqual(checked.value.books.first?.bookId, input.bookID)
        print("M2_SOURCE_EDIT old=\(originalRevision) new=\(revised) applied=\(receipt.binding.operationId) stale=\(conflict.binding.operationId) reason=\(conflict.data.error.details?.reason ?? "-") exactReplay=verified")
        await runtime.close()
    }

    private func editParams(_ source: M2SourceListEntry, name: String) throws -> M2SourceImportParams {
        var rules = try XCTUnwrap(source.bookSource)
        rules["bookSourceName"] = .string(name)
        return .init(sourceId: source.sourceId, name: name, baseUrl: source.baseUrl, bookSource: rules)
    }

    private func querySourceEdit(
        _ manager: SourceManagementCoordinator, params: M2SourceImportParams,
        expectedVersion: String, binding: M2RulesMutationBinding
    ) async throws -> M2RulesMutationReceipt? {
        let guarded = M2SourceImportParams(sourceId: params.sourceId, name: params.name, baseUrl: params.baseUrl,
            rules: params.rules, bookSource: params.bookSource, useSourceReplacement: params.useSourceReplacement,
            expectedVersion: expectedVersion)
        return try await manager.query(.init(operationId: binding.operationId, sequence: binding.sequence,
            mutation: .sourceImport(.init(params: guarded)))).receipt
    }

    @objc func test06GroupedImportAndGroupBatchOperations() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        XCTAssertFalse(library.supportsDedicatedSourceGroups)
        let sources = SourceManagementCoordinator(
            runtime: runtime, network: network, grouping: .derivedBookSource
        )
        let primary = M2BusinessFixture.Source(suite: "grouping", edition: "primary")
        let other = M2BusinessFixture.Source(suite: "grouping", edition: "other")
        let third = M2BusinessFixture.Source(suite: "grouping", edition: "third")

        let first = try await groupedCandidate(primary, name: "分组来源一", group: "Alpha")
        let second = try await groupedCandidate(other, name: "分组来源二", group: "Beta")
        let initial = try groupedDocument([first, second])
        let initialPreview = try await sources.previewGroupedImport(initial)
        XCTAssertTrue(initialPreview.existingVersions.isEmpty)
        let initialIDs = initialPreview.candidates.compactMap(\.sourceId)
        XCTAssertEqual(initialIDs, [primary.base, other.base])
        let primaryID = initialIDs[0]
        let otherID = initialIDs[1]
        let initialResult = try await sources.confirmGroupedImport(
            initialPreview, selected: Set(initialPreview.candidates.compactMap(\.sourceId)),
            strategy: .preserve
        )
        XCTAssertEqual(initialResult.backend, .derivedBookSource)
        XCTAssertNil(initialResult.atomicReceipt)
        XCTAssertEqual(initialResult.importedCount, 2)
        XCTAssertEqual(initialResult.failedCount, 0)
        var catalog = try await sources.groups()
        XCTAssertEqual(Set(catalog.groups.map(\.name)), ["Alpha", "Beta"])
        XCTAssertEqual(groupName(primaryID, in: catalog), "Alpha")
        XCTAssertEqual(groupName(otherID, in: catalog), "Beta")

        let staleDocument = try groupedDocument([
            try await groupedCandidate(primary, name: "旧预览来源", group: "Ignored")
        ])
        let stalePreview = try await sources.previewGroupedImport(staleDocument)
        let originalSources = try await sources.list(.init(sourceId: primaryID)).sources
        let original = try XCTUnwrap(originalSources.first)
        _ = try await sources.saveEdit(
            try editParams(original, name: "预览后已更新"),
            expectedVersion: try XCTUnwrap(original.sourceVersion)
        )
        do {
            _ = try await sources.confirmGroupedImport(
                stalePreview, selected: [primaryID], strategy: .preserve
            )
            XCTFail("A stale grouped-import preview overwrote a newer source version")
        } catch SourceManagementCoordinator.Failure.importPreviewChanged {
            XCTAssertNil(sources.pendingMutation)
        }

        let preserveDocument = try groupedDocument([
            try await groupedCandidate(primary, name: "保留分组更新", group: "RemoteChanged")
        ])
        let preservePreview = try await sources.previewGroupedImport(preserveDocument)
        XCTAssertNotNil(preservePreview.existingVersions[primaryID])
        let preserved = try await sources.confirmGroupedImport(
            preservePreview, selected: [primaryID], strategy: .preserve
        )
        XCTAssertEqual(preserved.backend, .derivedBookSource)
        XCTAssertEqual(preserved.importedCount, 1)
        let preservedSources = try await sources.list(.init(sourceId: primaryID)).sources
        XCTAssertEqual(preservedSources.first?.name, "保留分组更新")
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(primaryID, in: catalog), "Alpha")

        let thirdCandidate = try await groupedCandidate(third, name: "填充新来源", group: "")
        let fillDocument = try groupedDocument([
            try await groupedCandidate(other, name: "填充时保留已有分组", group: "RemoteBeta"),
            thirdCandidate
        ])
        let fillPreview = try await sources.previewGroupedImport(fillDocument)
        XCTAssertEqual(fillPreview.candidates.compactMap(\.sourceId), [otherID, third.base])
        let thirdID = third.base
        let filled = try await sources.confirmGroupedImport(
            fillPreview, selected: [otherID, thirdID], strategy: .fill,
            targetGroupName: "Filled"
        )
        XCTAssertEqual(filled.importedCount, 2)
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(otherID, in: catalog), "Beta")
        XCTAssertEqual(groupName(thirdID, in: catalog), "Filled")
        let filledSources = try await sources.list(.init(sourceId: otherID)).sources
        XCTAssertEqual(filledSources.first?.name, "填充时保留已有分组")

        let allDocument = try groupedDocument([
            try await groupedCandidate(primary, name: "全部移动一", group: "UnusedOne"),
            try await groupedCandidate(third, name: "全部移动三", group: "UnusedThree")
        ])
        let allPreview = try await sources.previewGroupedImport(allDocument)
        let all = try await sources.confirmGroupedImport(
            allPreview, selected: [primaryID, thirdID], strategy: .all,
            targetGroupName: "AllTarget"
        )
        XCTAssertEqual(all.importedCount, 2)
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(primaryID, in: catalog), "AllTarget")
        XCTAssertEqual(groupName(thirdID, in: catalog), "AllTarget")
        let allGroup = try XCTUnwrap(catalog.groups.first { $0.name == "AllTarget" })

        do {
            _ = try await sources.createGroup(name: "Manual")
            XCTFail("An empty standalone group cannot be represented by Library47 source fields")
        } catch SourceManagementCoordinator.Failure.standaloneGroupUnavailable {
            XCTAssertNil(sources.pendingMutation)
        }

        let disabled = try await sources.setGroupEnabled(groupId: allGroup.groupId, enabled: false)
        XCTAssertEqual(disabled.count, 2)
        let disabledList = try await sources.list()
        XCTAssertTrue(disabledList.sources.filter { [primaryID, thirdID].contains($0.sourceId) }
            .allSatisfy { !$0.enabled })
        let enabled = try await sources.setGroupEnabled(groupId: allGroup.groupId, enabled: true)
        XCTAssertEqual(enabled.count, 2)
        let enabledList = try await sources.list()
        XCTAssertTrue(enabledList.sources.filter { [primaryID, thirdID].contains($0.sourceId) }
            .allSatisfy(\.enabled))

        let check = try await sources.check(.init(
            reportVersion: .v2, mode: .search, sourceIds: [primaryID, thirdID],
            keyword: M2BusinessFixture.title, timeoutMs: 12_000,
            levels: [.l1, .l2, .l3, .l4, .l5]
        ))
        XCTAssertEqual(Set(check.results.map(\.sourceId)), [primaryID, thirdID])
        for result in check.results {
            XCTAssertTrue(result.available, "\(result.sourceId): \(result.failureReason ?? "-")")
            XCTAssertEqual(result.report?.steps.filter { $0.status == .pass }.map(\.level),
                           [.l1, .l2, .l3, .l4, .l5])
        }

        let renamed = try await sources.renameGroup(groupId: allGroup.groupId, name: "Renamed")
        XCTAssertEqual(renamed.action, .rename)
        XCTAssertEqual(Set(renamed.affectedSourceIds), [primaryID, thirdID])
        catalog = try await sources.groups()
        let renamedGroup = try XCTUnwrap(catalog.groups.first { $0.name == "Renamed" })
        XCTAssertNotEqual(renamedGroup.groupId, allGroup.groupId)
        XCTAssertEqual(groupName(primaryID, in: catalog), "Renamed")
        XCTAssertEqual(groupName(thirdID, in: catalog), "Renamed")

        let movedOut = try await sources.assignSources([thirdID], toGroup: nil)
        XCTAssertEqual(movedOut.action, .assign)
        XCTAssertEqual(movedOut.groupId, "")
        XCTAssertEqual(movedOut.affectedSourceIds, [thirdID])
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(thirdID, in: catalog), "")

        let movedIn = try await sources.assignSources([thirdID], toGroup: renamedGroup.groupId)
        XCTAssertEqual(movedIn.action, .assign)
        XCTAssertEqual(movedIn.groupId, renamedGroup.groupId)
        XCTAssertEqual(movedIn.affectedSourceIds, [thirdID])
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(thirdID, in: catalog), "Renamed")

        let movedOutAgain = try await sources.assignSources([thirdID], toGroup: nil)
        XCTAssertEqual(movedOutAgain.affectedSourceIds, [thirdID])
        catalog = try await sources.groups()
        XCTAssertEqual(groupName(thirdID, in: catalog), "")

        let deleted = try await sources.deleteGroup(groupId: renamedGroup.groupId)
        XCTAssertEqual(deleted.action, .delete)
        XCTAssertEqual(deleted.affectedSourceIds, [primaryID])
        catalog = try await sources.groups()
        let groupsAfterDelete = try await sources.groups().groups
        XCTAssertFalse(groupsAfterDelete.contains { $0.groupId == renamedGroup.groupId })
        XCTAssertEqual(groupName(primaryID, in: catalog), "")
        let retained = try await sources.list()
        XCTAssertEqual(
            Set(retained.sources.map(\.sourceId).filter { [primaryID, thirdID].contains($0) }),
            [primaryID, thirdID]
        )
        print("M2_GROUPED_IMPORT preserve=true fill=true all=true existingVersionFence=true groupCRUD=true groupCheck=L1-L5")
        await runtime.close()
    }

    @objc func test06aLostMutationACKKeepsExactPendingIdentity() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        let input = M2BusinessFixture.Source(suite: "lostack", edition: "primary")
        let manager = SourceManagementCoordinator(runtime: runtime, network: network)
        _ = try await m2Import(input, with: manager)
        let listed = try await manager.list(.init(sourceId: input.id))
        let source = try XCTUnwrap(listed.sources.first)
        let originalVersion = try XCTUnwrap(source.sourceVersion)
        let params = try editParams(source, name: "丢失 ACK 原操作")

        var simulatedFailure: CoreRequestFailure?
        do {
            _ = try await runtime.request(ReaderM2.rulesMutationApply, .init(
                operationId: "invalid", sequence: 0,
                mutation: .sourceImport(.init(params: params))
            ))
        } catch let failure as CoreRequestFailure {
            simulatedFailure = failure
        }
        let lostACK = try XCTUnwrap(simulatedFailure)
        var exactQueries = 0
        manager.mutationApplyForTesting = { original in
            _ = try await runtime.request(ReaderM2.rulesMutationApply, original)
            throw lostACK
        }
        manager.mutationQueryForTesting = { query in
            if query.operationId != nil, query.expected != nil {
                exactQueries += 1
                if exactQueries == 1 { throw CoreBridgeFailure.endpointMismatch }
            }
            return try await runtime.request(ReaderM2.rulesMutationQuery, query).value
        }

        var unresolved: M2RulesMutationApplyParams?
        do {
            _ = try await manager.saveEdit(params, expectedVersion: originalVersion)
            XCTFail("A committed mutation with a lost ACK must not report plain success")
        } catch SourceManagementCoordinator.Failure.originalUnresolved(let original, _) {
            unresolved = original
        }
        manager.mutationApplyForTesting = nil
        manager.mutationQueryForTesting = nil
        let original = try XCTUnwrap(unresolved)
        XCTAssertEqual(manager.pendingMutation?.operationId, original.operationId)

        let exact = try await runtime.request(ReaderM2.rulesMutationQuery, .init(
            operationId: original.operationId, expected: original
        )).value
        guard case .sourceImport(let exactReceipt)? = exact.receipt else {
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        let foreignReceipt = M2RulesMutationReceipt.sourceImport(.init(
            binding: .init(operationId: "foreign-operation", sequence: original.sequence + 1,
                           payloadFingerprint: exactReceipt.binding.payloadFingerprint),
            ackFingerprint: exactReceipt.ackFingerprint,
            data: exactReceipt.data
        ))
        manager.mutationQueryForTesting = { _ in
            .init(head: exact.head, receipt: foreignReceipt)
        }
        do {
            _ = try await manager.verifyPending(expectedOperationId: original.operationId)
            XCTFail("A mismatched receipt must not clear the pending operation")
        } catch CoreBridgeFailure.endpointMismatch {
        }
        XCTAssertEqual(manager.pendingMutation?.operationId, original.operationId)
        manager.mutationQueryForTesting = nil

        let receipt = try await manager.verifyPending(expectedOperationId: original.operationId)
        guard case .sourceImport(let recovered)? = receipt else {
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(recovered.binding.operationId, original.operationId)
        XCTAssertNil(manager.pendingMutation)
        let current = try await manager.list(.init(sourceId: input.id)).sources.first
        XCTAssertEqual(current?.name, "丢失 ACK 原操作")
        print("M2_SOURCE_LOST_ACK operation=\(original.operationId) exactQueryFailures=1 mismatchedReceiptRejected=true pendingPreserved=true recovered=true")
        await runtime.close()
    }

    @objc func test06bSequentialGroupEditReportsPartialAndCompensates() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        let sources = SourceManagementCoordinator(
            runtime: runtime, network: network, grouping: .derivedBookSource
        )
        let primary = M2BusinessFixture.Source(suite: "partial", edition: "primary")
        let other = M2BusinessFixture.Source(suite: "partial", edition: "other")
        let document = try groupedDocument([
            try await groupedCandidate(primary, name: "部分写入一", group: "Original"),
            try await groupedCandidate(other, name: "部分写入二", group: "Original")
        ])
        let preview = try await sources.previewGroupedImport(document)
        let ids = Set(preview.candidates.compactMap(\.sourceId))
        let imported = try await sources.confirmGroupedImport(
            preview, selected: ids, strategy: .preserve
        )
        XCTAssertEqual(imported.importedCount, 2)
        let catalog = try await sources.groups()
        let original = try XCTUnwrap(
            catalog.groups.first { $0.name == "Original" }
        )

        var calls = 0
        sources.sequentialGroupEditForTesting = { params, version in
            calls += 1
            if calls == 2 { throw SimulatedSequentialSourceEditFailure() }
            return try await sources.saveEdit(params, expectedVersion: version)
        }
        let result = try await sources.renameGroup(groupId: original.groupId, name: "Renamed")
        sources.sequentialGroupEditForTesting = nil

        XCTAssertFalse(result.isComplete)
        XCTAssertEqual(result.attemptedSourceIds.count, 2)
        XCTAssertEqual(result.affectedSourceIds, [])
        XCTAssertEqual(result.compensatedSourceIds.count, 1)
        XCTAssertEqual(result.failedSourceIds.count, 1)
        XCTAssertEqual(result.receipts.count, 2)
        let afterCatalog = try await sources.groups()
        XCTAssertTrue(catalog.groups.contains { $0.name == "Original" })
        XCTAssertFalse(afterCatalog.groups.contains { $0.name == "Renamed" })
        XCTAssertTrue(ids.allSatisfy { groupName($0, in: afterCatalog) == "Original" })
        print("M2_SOURCE_PARTIAL commit=1 failure=1 compensated=1 final=original")
        await runtime.close()
    }

    @objc func test06cSequentialGroupEditKeepsUnresolvedReceipt() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        let sources = SourceManagementCoordinator(
            runtime: runtime, network: network, grouping: .derivedBookSource
        )
        let primary = M2BusinessFixture.Source(suite: "partialack", edition: "primary")
        let other = M2BusinessFixture.Source(suite: "partialack", edition: "other")
        let document = try groupedDocument([
            try await groupedCandidate(primary, name: "部分回执一", group: "OriginalACK"),
            try await groupedCandidate(other, name: "部分回执二", group: "OriginalACK")
        ])
        let preview = try await sources.previewGroupedImport(document)
        let ids = preview.candidates.compactMap(\.sourceId).sorted()
        let imported = try await sources.confirmGroupedImport(
            preview, selected: Set(ids), strategy: .preserve
        )
        XCTAssertEqual(imported.importedCount, 2)
        let catalog = try await sources.groups()
        let original = try XCTUnwrap(
            catalog.groups.first { $0.name == "OriginalACK" }
        )

        var applies = 0
        sources.mutationApplyForTesting = { original in
            let receipt = try await runtime.request(ReaderM2.rulesMutationApply, original).value
            applies += 1
            if applies == 2 { throw CoreBridgeFailure.endpointMismatch }
            return receipt
        }
        sources.mutationQueryForTesting = { query in
            if query.operationId != nil, query.expected != nil {
                throw CoreBridgeFailure.endpointMismatch
            }
            return try await runtime.request(ReaderM2.rulesMutationQuery, query).value
        }

        let result = try await sources.renameGroup(groupId: original.groupId, name: "RenamedACK")
        sources.mutationApplyForTesting = nil
        sources.mutationQueryForTesting = nil

        XCTAssertFalse(result.isComplete)
        XCTAssertEqual(result.affectedSourceIds, [ids[0]])
        XCTAssertEqual(result.unresolvedSourceIds, [ids[1]])
        XCTAssertTrue(result.unappliedSourceIds.isEmpty)
        XCTAssertTrue(result.compensatedSourceIds.isEmpty)
        XCTAssertEqual(result.receipts.count, 1)
        let unresolved = try XCTUnwrap(sources.pendingMutation)
        let recovered = try await sources.verifyPending(expectedOperationId: unresolved.operationId)
        guard case .sourceImport(let terminal)? = recovered else {
            XCTFail("The second committed group edit did not retain its exact receipt")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(terminal.data.sourceId, ids[1])
        XCTAssertNil(sources.pendingMutation)
        let afterCatalog = try await sources.groups()
        XCTAssertTrue(ids.allSatisfy { groupName($0, in: afterCatalog) == "RenamedACK" })
        print("M2_SOURCE_PARTIAL_ACK affected=1 unresolved=1 pendingPreserved=true recovered=true")
        await runtime.close()
    }

    @objc func test07BookSourceSubscriptionUsesTypeZero() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (library, network) = try await m2Open(root, fresh: true)
        let runtime = library.runtime
        let sources = SourceManagementCoordinator(runtime: runtime, network: network)
        let url = try XCTUnwrap(URL(string: M2BusinessFixture.base + "/books/subtype/primary/package/1"))
        let saved = try await sources.saveSourceSubscription(name: "类型零订阅", url: url, existing: nil)
        guard case .ruleSubPut(let receipt) = saved else {
            XCTFail("Subscription save did not return rule-sub.put")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        XCTAssertEqual(receipt.data.sub.type, 0)
        XCTAssertTrue(receipt.data.sub.isBookSourceSubscription)
        let listed = try await sources.subscriptions()
        XCTAssertEqual(listed.subs.map(\.id), [receipt.data.sub.id])
        XCTAssertTrue(listed.subs.allSatisfy(\.isBookSourceSubscription))
        let preview = try await sources.fetchSubscriptionPreview(receipt.data.sub)
        XCTAssertEqual(preview.subscriptionId, receipt.data.sub.id)
        XCTAssertEqual(preview.changes.map(\.kind), [.added])
        let rows = [
            M2RuleSubData(id: 1, name: "book", url: "https://example.test/book", type: 0,
                          customOrder: 0, autoUpdate: false, update: 0),
            M2RuleSubData(id: 2, name: "rss", url: "https://example.test/rss", type: 1,
                          customOrder: 0, autoUpdate: false, update: 0),
            M2RuleSubData(id: 3, name: "legacy", url: "https://example.test/legacy", type: 3,
                          customOrder: 0, autoUpdate: false, update: 0),
            M2RuleSubData(id: 4, name: "replace", url: "https://example.test/replace", type: 2,
                          customOrder: 0, autoUpdate: false, update: 0)
        ]
        XCTAssertEqual(rows.filter(\.isBookSourceSubscription).map(\.id), [1, 3])
        print("M2_RULE_SUB_TYPE saved=0 preview=bookSource filter=bookSourceAndLegacy3")
        await runtime.close()
    }

    @objc func test08DedicatedGroupWiresOnLegacyCore() async throws {
        let root = try m2Support().appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let (runtime, network) = try await m2OpenLegacyGroupingRuntime(root)
        let sources = SourceManagementCoordinator(
            runtime: runtime, network: network, grouping: .catalogMutation
        )
        let primary = M2BusinessFixture.Source(suite: "grouping", edition: "primary")
        let other = M2BusinessFixture.Source(suite: "grouping", edition: "other")
        let document = try groupedDocument([
            try await groupedCandidate(primary, name: "线路来源一", group: "WireAlpha"),
            try await groupedCandidate(other, name: "线路来源二", group: "WireBeta")
        ])
        let preview = try await sources.previewGroupedImport(document)
        let ids = preview.candidates.compactMap(\.sourceId)
        XCTAssertEqual(ids, [primary.base, other.base])
        let primaryID = ids[0]
        let imported = try await sources.confirmGroupedImport(
            preview, selected: Set(preview.candidates.compactMap(\.sourceId)), strategy: .preserve
        )
        XCTAssertEqual(imported.backend, .catalogMutation)
        XCTAssertEqual(imported.importedCount, 2)
        XCTAssertEqual(imported.failedCount, 0)
        let grouped = try XCTUnwrap(imported.atomicReceipt)
        XCTAssertEqual(grouped.method, .sourceImportGrouped)
        XCTAssertEqual(grouped.data.importedCount, 2)

        let created = try await sources.createGroup(name: "WireManual")
        XCTAssertEqual(created.action, .create)
        guard case .sourceGroupMutate = try XCTUnwrap(created.receipts.first) else {
            XCTFail("Legacy group create did not use source.group.mutate")
            throw M2BusinessFixture.Failure.incorrectProtocolVariant
        }
        let manualID = created.groupId
        let assigned = try await sources.assignSources([primaryID], toGroup: manualID)
        XCTAssertEqual(assigned.action, .assign)
        XCTAssertEqual(assigned.affectedSourceIds, [primaryID])

        let disabled = try await sources.setGroupEnabled(groupId: manualID, enabled: false)
        XCTAssertEqual(disabled.count, 1)
        let enabled = try await sources.setGroupEnabled(groupId: manualID, enabled: true)
        XCTAssertEqual(enabled.count, 1)

        let renamed = try await sources.renameGroup(groupId: manualID, name: "WireRenamed")
        XCTAssertEqual(renamed.action, .rename)
        let deleted = try await sources.deleteGroup(groupId: renamed.groupId)
        XCTAssertEqual(deleted.action, .delete)
        XCTAssertEqual(deleted.affectedSourceIds, [primaryID])
        let catalog = try await sources.groups()
        XCTAssertEqual(groupName(primaryID, in: catalog), "")
        XCTAssertTrue(catalog.groups.contains { $0.name == "WireBeta" })

        print("M2_GROUP_WIRE method=source.import.grouped groupCRUD=source.group.mutate enabled=source.update")
        await runtime.close()
    }

    private func groupedCandidate(
        _ source: M2BusinessFixture.Source, name: String, group: String
    ) async throws -> M2SourceImportParams {
        var params = try await source.importParams()
        var bookSource = try XCTUnwrap(params.bookSource)
        bookSource["bookSourceName"] = .string(name)
        bookSource["bookSourceGroup"] = .string(group)
        params = .init(sourceId: params.sourceId, bookSource: bookSource)
        return params
    }

    private func groupedDocument(_ items: [M2SourceImportParams]) throws -> Data {
        let values = try items.map { item in
            ReaderM1JSONValue.object(try XCTUnwrap(item.bookSource))
        }
        return try JSONEncoder().encode(values)
    }

    private func groupName(_ sourceId: String, in catalog: M2SourceGroupCatalogData) -> String {
        guard let membership = catalog.memberships.first(where: { $0.sourceId == sourceId }) else { return "" }
        return catalog.groups.first { $0.groupId == membership.groupId }?.name ?? ""
    }
}
