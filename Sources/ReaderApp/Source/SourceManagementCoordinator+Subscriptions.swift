import Foundation
import ReaderCoreBridge
import ReaderHost

extension SourceManagementCoordinator {
    func subscriptions() async throws -> M2RuleSubListData {
        try await runtime.request(ReaderM2.ruleSubList, .init()).value
    }

    func subscription(_ params: M2RuleSubKeyParams) async throws -> M2RuleSubGetData {
        try await runtime.request(ReaderM2.ruleSubGet, params).value
    }

    func saveSourceSubscription(name: String, url: URL,
                                existing: M2RuleSubData?) async throws -> M2RulesMutationReceipt {
        let id = existing?.id ?? Int64.random(in: 1...Int64.max / 1024)
        let params = M2RuleSubPutParams(
            id: id, name: name, url: url.absoluteString, type: M2RuleSubData.bookSourceType,
            customOrder: existing?.customOrder,
            autoUpdate: existing?.autoUpdate, update: existing?.update
        )
        return try await apply(.ruleSubPut(.init(params: params))) {
            let current = try await self.subscription(.init(id: id)).sub
            if let existing {
                guard let current, current.isBookSourceSubscription, current.name == existing.name,
                      current.url == existing.url, current.update == existing.update,
                      current.customOrder == existing.customOrder,
                      current.autoUpdate == existing.autoUpdate else {
                    throw Failure.invalidSubscription
                }
            } else if current != nil {
                throw Failure.invalidSubscription
            }
        }
    }

    func putSubscription(_ params: M2RuleSubPutParams) async throws -> M2RulesMutationReceipt {
        try await apply(.ruleSubPut(.init(params: params)))
    }

    func deleteSubscription(_ params: M2RuleSubKeyParams) async throws -> M2RulesMutationReceipt {
        try await apply(.ruleSubDelete(.init(params: params)))
    }

    func previewSubscription(
        _ params: M2RuleSubUpdatePreviewParams
    ) async throws -> M2RuleSubUpdatePreviewData {
        try await runtime.request(ReaderM2.ruleSubUpdatePreviewV1, params).value
    }

    func fetchSubscriptionPreview(
        _ sub: M2RuleSubData
    ) async throws -> M2RuleSubUpdatePreviewData {
        guard sub.isBookSourceSubscription, let url = URL(string: sub.url) else {
            throw Failure.invalidSubscription
        }
        guard let network else { throw Failure.loginHostUnavailable }
        let head = try await runtime.request(ReaderM2.rulesMutationQuery, .init()).value.head
        let remoteJson = try await network.fetchDocumentText(url: url, timeoutMs: 30_000)
        let expectation = M2RuleSubUpdatePreviewExpected(
            subscription: .init(id: sub.id, name: sub.name, url: sub.url, type: sub.type,
                                customOrder: sub.customOrder, autoUpdate: sub.autoUpdate,
                                update: sub.update),
            rulesHead: head.map {
                .init(operationId: $0.operationId, sequence: $0.sequence,
                      payloadFingerprint: $0.payloadFingerprint)
            }
        )
        return try await previewSubscription(.init(
            subscriptionId: sub.id, remoteJson: remoteJson,
            targetKind: .bookSource, expected: expectation
        ))
    }

    func previewImportURL(_ url: URL) async throws -> GroupedSourceImportPreview {
        guard let network else { throw Failure.loginHostUnavailable }
        let text = try await network.fetchDocumentText(url: url, timeoutMs: 30_000)
        let data = Data(text.utf8)
        guard data.count <= 8 * 1_024 * 1_024 else { throw SourceDocumentFile.Failure.exceedsLimit }
        return try await previewGroupedImport(data)
    }

    func confirmSubscription(
        _ preview: M2RuleSubUpdatePreviewData, sourceIds: [String]
    ) async throws -> M2RulesMutationReceipt {
        let selectable = Set(preview.changes.filter {
            $0.kind == .added || $0.kind == .update
        }.map(\.sourceId))
        guard !sourceIds.isEmpty, Set(sourceIds).count == sourceIds.count,
              Set(sourceIds).isSubset(of: selectable) else {
            throw Failure.importPreviewChanged
        }
        return try await apply(.ruleSubUpdateApplyV1(.init(params: .init(
            planId: preview.planId, sourceIds: sourceIds
        ))))
    }
}
