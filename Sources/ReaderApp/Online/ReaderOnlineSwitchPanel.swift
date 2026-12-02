import Combine
import SwiftUI
import UIKit
#if DEBUG
import OSLog
import CryptoKit
#endif

/// Bounded presentation cache: candidates/query/timing survive closing the
/// switch sheet. Core remains the owner of books, catalogs and transactions.
@MainActor final class ReaderSwitchPresentationCache {
    static let shared = ReaderSwitchPresentationCache()
    private struct Entry {
        let state: ReaderOnlineWorkspaceModel
        let candidates: ReaderSwitchCandidateHost
        #if DEBUG
        let evidence: ReaderOnlineSearchEvidence
        #endif
    }
    private var entries: [String: Entry] = [:]
    private var order: [String] = []
    func state(for identity: String, initialQuery: String) -> ReaderOnlineWorkspaceModel {
        entry(for: identity, initialQuery: initialQuery).state
    }
    func candidateHost(for identity: String, initialQuery: String) -> ReaderSwitchCandidateHost {
        entry(for: identity, initialQuery: initialQuery).candidates
    }
    #if DEBUG
    func searchEvidence(for identity: String, initialQuery: String) -> ReaderOnlineSearchEvidence {
        entry(for: identity, initialQuery: initialQuery).evidence
    }
    #endif
    private func entry(for identity: String, initialQuery: String) -> Entry {
        if let entry = entries[identity] { return entry }
        let state = ReaderOnlineWorkspaceModel(); state.query = initialQuery
        #if DEBUG
        let evidence = ReaderOnlineSearchEvidence(attachingTo: state, expectedMode: ReaderOnlineSearchEvidence.switchMode)
        let entry = Entry(state: state, candidates: ReaderSwitchCandidateHost(state: state, currentBookID: identity), evidence: evidence)
        #else
        let entry = Entry(state: state, candidates: ReaderSwitchCandidateHost(state: state, currentBookID: identity))
        #endif
        entries[identity] = entry; order.append(identity)
        while order.count > 8 {
            let evicted = order.removeFirst()
            if let entry = entries.removeValue(forKey: evicted) {
                entry.state.retireCachedDiscovery()
                entry.candidates.retire()
            }
        }
        return entry
    }
}

/// A presentation read of Core's candidate relation. Search results are input
/// only; this owner never decides whether two books are the same work.
@MainActor final class ReaderSwitchCandidateAdmission: ObservableObject {
    enum Phase: Equatable { case inactive, pending, ready, failed(String) }
    struct Context: Hashable {
        let book: ReaderBook
        let sessionID: UUID
        let presentationID: UUID
        // Swift String equality is not a byte identity for a Core input.
        private let bookBytes: [Data]
        init(book: ReaderBook, sessionID: UUID, presentationID: UUID) {
            self.book = book; self.sessionID = sessionID; self.presentationID = presentationID
            bookBytes = [book.sourceId, book.bookId, book.title, book.author].map { Data($0.utf8) }
        }
        func matches(_ other: ReaderBook) -> Bool {
            book == other && bookBytes == [other.sourceId, other.bookId, other.title, other.author].map { Data($0.utf8) }
        }
    }
    fileprivate struct Input: Equatable {
        let context: Context
        let query: Data
        let results: [ReaderOnlineCandidate]
        let resultBytes: [[Data?]]
        let sourceBytes: [[Data]]
        let sourceReadRevision: Int
        let sourceLoading: Bool
    }
    struct Snapshot: Equatable {
        let generation: UUID
        let candidates: [ReaderOnlineCandidate]
        fileprivate let input: Input
    }
    @Published private(set) var phase: Phase = .inactive
    @Published private(set) var snapshot: Snapshot?
    private weak var state: ReaderOnlineWorkspaceModel?
    private var context: Context?
    private var service: (any ReaderSourceSwitchCandidateServing)?
    private var observation: AnyCancellable?
    private var coalescing: Task<Void, Never>?
    private var read: Task<Void, Never>?
    private var readGeneration = UUID()
    private var requestedInput: Input?
    private var inputMayHaveChanged = false

    init(state: ReaderOnlineWorkspaceModel) {
        self.state = state
        observation = state.objectWillChange.sink { [weak self] in self?.scheduleRefresh() }
    }
    deinit { coalescing?.cancel(); read?.cancel() }

    func activate(book: ReaderBook, sessionID: UUID, presentationID: UUID, service: any ReaderLibraryServing) {
        let next = Context(book: book, sessionID: sessionID, presentationID: presentationID)
        cancelRead(); requestedInput = nil; snapshot = nil
        context = next
        self.service = service as? any ReaderSourceSwitchCandidateServing
        phase = .pending
        scheduleRefresh()
    }
    func retire(presentationID: UUID) {
        guard context?.presentationID == presentationID else { return }
        context = nil; service = nil; requestedInput = nil; inputMayHaveChanged = false
        coalescing?.cancel(); coalescing = nil; cancelRead()
        snapshot = nil; phase = .inactive
    }
    func retire() {
        if let context { retire(presentationID: context.presentationID) }
    }
    func retry() {
        guard context != nil else { return }
        cancelRead(); requestedInput = nil; snapshot = nil; phase = .pending
        scheduleRefresh()
    }
    var currentPhase: Phase {
        guard context != nil else { return .inactive }
        guard let input = currentInput(), !input.sourceLoading, input == requestedInput else { return .pending }
        return phase
    }
    var currentSnapshot: Snapshot? {
        guard currentPhase == .ready, let snapshot, snapshot.input == currentInput() else { return nil }
        return snapshot
    }
    func snapshot(for expected: Context) -> Snapshot? {
        context == expected ? currentSnapshot : nil
    }
    func presentationPhase(for expected: Context) -> Phase {
        context == expected ? currentPhase : .pending
    }
    func candidate(_ rendered: ReaderOnlineCandidate, generation: UUID) -> ReaderOnlineCandidate? {
        guard !inputMayHaveChanged, let snapshot = currentSnapshot, snapshot.generation == generation,
              let current = snapshot.candidates.first(where: { Self.sameCandidate($0, rendered) }) else { return nil }
        return current
    }
    private static func candidateBytes(_ candidate: ReaderOnlineCandidate) -> [Data?] {
        [Data(candidate.sourceId.utf8), Data(candidate.bookId.utf8), Data(candidate.title.utf8),
         Data(candidate.author.utf8), candidate.coverUrl.map { Data($0.utf8) }, candidate.coreBook]
    }
    private static func sameCandidate(_ lhs: ReaderOnlineCandidate, _ rhs: ReaderOnlineCandidate) -> Bool {
        candidateBytes(lhs) == candidateBytes(rhs)
    }
    private func currentInput() -> Input? {
        guard let state, let context, state.isCurrentDiscoveryPresentation(context.presentationID) else { return nil }
        return Input(context: context, query: Data(state.query.utf8), results: state.results,
            resultBytes: state.results.map(Self.candidateBytes),
            sourceBytes: state.sources.map {
                [Data($0.sourceId.utf8), Data($0.version.utf8), Data([$0.enabled ? 1 : 0]), $0.definition]
            }, sourceReadRevision: state.sourceReadRevision, sourceLoading: state.sourceLoading)
    }
    private func scheduleRefresh() {
        guard context != nil else { return }
        // objectWillChange precedes storage. Close the click gate immediately,
        // then sample the whole updated workspace once on the next actor turn.
        inputMayHaveChanged = true
        guard coalescing == nil else { return }
        coalescing = Task { @MainActor [weak self] in
            await Task.yield()
            guard !Task.isCancelled, let self else { return }
            self.coalescing = nil
            self.refresh()
        }
    }
    private func cancelRead() {
        readGeneration = UUID(); read?.cancel(); read = nil
    }
    private func refresh() {
        guard let input = currentInput() else {
            if let context { retire(presentationID: context.presentationID) }
            return
        }
        inputMayHaveChanged = false
        if requestedInput == input { return }
        cancelRead(); requestedInput = input; snapshot = nil; phase = .pending
        guard !input.sourceLoading else { return }
        guard let service else {
            phase = .failed("当前服务尚未提供候选来源核对，已有正文和阅读位置保留。")
            return
        }
        let generation = readGeneration
        read = Task { @MainActor [weak self, service] in
            do {
                let admitted = try await service.sourceSwitchCandidates(for: input.context.book, among: input.results)
                guard !Task.isCancelled, let self, self.readGeneration == generation,
                      self.currentInput() == input else { return }
                self.snapshot = Snapshot(generation: generation, candidates: admitted, input: input)
                self.phase = .ready; self.read = nil
            } catch {
                guard !Task.isCancelled, let self, self.readGeneration == generation,
                      self.currentInput() == input else { return }
                if case ReaderLibraryError.core(_, _, _, let reason) = error, reason == "CURSOR_STALE" {
                    self.phase = .failed("书源或候选信息已更新，请重新核对。")
                } else { self.phase = .failed(error.localizedDescription) }
                self.read = nil
            }
        }
    }
}

#if DEBUG
/// Only the selected physical search mode observes its existing production
/// workspace. No source, request, cancellation or persistence owner is changed.
@MainActor final class ReaderOnlineSearchEvidence: ObservableObject {
    nonisolated static let switchMode = "physical-v4-04-search-trace-v1"
    nonisolated static let globalMode = "physical-v4-02-search-trace-v1"
    nonisolated static let globalHeaderIdentifier = "online-search-trace-owner"
    private static var attachedWorkspace = false
    @Published private(set) var proof = ""
    let enabled: Bool
    private var publishedVersion = 0

    init(attachingTo state: ReaderOnlineWorkspaceModel, expectedMode: String) {
        let environment = ProcessInfo.processInfo.environment
        #if targetEnvironment(simulator)
        enabled = false
        #else
        enabled = [Self.switchMode, Self.globalMode].contains(expectedMode)
            && environment["READER_V4_SEARCH_TRACE_MODE"] == expectedMode
            && !Self.attachedWorkspace && state.searchTraceSink == nil
            && environment["READER_V4_SEARCH_TRACE_RUN_ID"].flatMap(UUID.init(uuidString:)).map {
                $0.uuidString.lowercased() == environment["READER_V4_SEARCH_TRACE_RUN_ID"]
            } == true
            && Bundle.main.bundleIdentifier == "io.reader.minliny.free"
            && UIDevice.current.userInterfaceIdiom == .phone && environment["SIMULATOR_UDID"] == nil
        #endif
        guard enabled, let runID = environment["READER_V4_SEARCH_TRACE_RUN_ID"], state.searchTraceSink == nil else { return }
        Self.attachedWorkspace = true
        let collector = ReaderOnlineSearchTraceCollector(mode: expectedMode, runID: runID) { [weak self] value, version in
            Task { @MainActor [weak self] in
                guard let self, version > self.publishedVersion else { return }
                self.publishedVersion = version; self.proof = value
            }
        }
        state.searchTraceSink = { collector.receive($0) }
    }
}

/// The sink only admits bounded values under a short memory lock. A single
/// coalescing writer performs all encoding and I/O off the observed executors.
/// A captured snapshot proves observed event closure, never network freshness
/// or worker quiescence. Late Host events revise the same owned snapshot.
private final class ReaderOnlineSearchTraceCollector: @unchecked Sendable {
    private struct Buffer {
        var events: [UInt32: ReaderSearchTraceEvent] = [:]
        var exportRequested = false
    }
    private struct Generation: Encodable {
        let searchID: UUID
        let events: [ReaderSearchTraceEvent]
        let sequenceContiguous: Bool
        let observerFinished: Bool
        let observedCallsClosed: Bool
        let coreExecutionRetirementProven: Bool
        let sourceBindingsWellFormed: Bool
        let transportAttempted: Bool
        let httpNetworkLoadCount: Int
        let httpLocalCacheCount: Int
        let incomplete: Bool
    }
    private struct Snapshot: Encodable {
        let schemaVersion = 3
        let mode: String
        let runID: String
        let version: Int
        let status: String
        let transportQuiescenceProven = false
        let collectorLimited: Bool
        let generations: [Generation]
    }
    private struct Proof: Encodable {
        let r: String; let g: String; let n: Int; let e: Int; let f: Int
        let c: Int? // Only global mode adds strict Core-retired generation count.
        let s: String; let h: String; let v: Int
    }
    private let mode: String
    private let runID: String
    private let publish: @Sendable (String, Int) -> Void
    private let lock = NSLock()
    private let writer = DispatchQueue(label: "io.reader.minliny.v4-search-trace", qos: .utility)
    private var buffers: [UUID: Buffer] = [:]
    private var order: [UUID] = []
    private var version = 0
    private var dirtyVersion = 0
    private var scheduled = false
    private var limited = false
    private var failed = false
    // Writer-only ownership; no caller supplies a path or accesses business data.
    private var directory: URL?
    private var marker: Data?

    init(mode: String, runID: String, publish: @escaping @Sendable (String, Int) -> Void) {
        self.mode = mode; self.runID = runID; self.publish = publish
    }
    func receive(_ event: ReaderSearchTraceEvent) {
        let enqueue: Bool = lock.withLock {
            guard !failed else { return false }
            if buffers[event.searchID] == nil {
                guard order.count < 2 else {
                    guard !limited else { return false }
                    limited = true; version += 1; dirtyVersion = version
                    if scheduled { return false }; scheduled = true; return true
                }
                order.append(event.searchID); buffers[event.searchID] = Buffer()
            }
            guard (1...2048).contains(event.sequence), buffers[event.searchID]?.events[event.sequence] == nil else {
                guard !limited else { return false }
                limited = true; version += 1; dirtyVersion = version
                if scheduled { return false }; scheduled = true; return true
            }
            buffers[event.searchID]?.events[event.sequence] = event; version += 1
            if [.generationFinished, .generationStopped, .traceLimitReached].contains(event.stage) {
                buffers[event.searchID]?.exportRequested = true
            }
            guard buffers[event.searchID]?.exportRequested == true else { return false }
            dirtyVersion = version
            guard !scheduled else { return false }; scheduled = true; return true
        }
        if enqueue { writer.async { self.writeSnapshots() } }
    }
    private func writeSnapshots() {
        while true {
            let input = lock.withLock { (buffers, order, version, dirtyVersion, limited) }
            let generations = input.1.compactMap { id in input.0[id].map { generation(id, events: Array($0.events.values)) } }
            let status = input.4 || generations.contains(where: \.incomplete) ? "incomplete" : "captured"
            let snapshot = Snapshot(mode: mode, runID: runID, version: input.2, status: status,
                collectorLimited: input.4, generations: generations)
            do {
                let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
                let bytes = try encoder.encode(snapshot)
                try write(bytes)
                let sha = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
                let proof = Proof(r: runID, g: input.1.last?.uuidString.lowercased() ?? "", n: generations.count,
                    e: generations.reduce(0) { $0 + $1.events.count }, f: generations.filter(\.observerFinished).count,
                    c: mode == ReaderOnlineSearchEvidence.globalMode ? generations.filter(\.coreExecutionRetirementProven).count : nil,
                    s: status, h: sha, v: input.2)
                let value = try encoder.encode(proof)
                guard value.count <= 256 else { throw CocoaError(.fileWriteUnknown) }
                let settled = lock.withLock { () -> Bool in
                    guard dirtyVersion == input.3 else { return false }; scheduled = false; return true
                }
                if settled { publish(String(decoding: value, as: UTF8.self), input.2); return }
            } catch {
                lock.withLock { failed = true; scheduled = false }
                // Do not expose errors that can contain paths or source URLs.
                let value = Proof(r: runID, g: "", n: generations.count, e: 0, f: 0,
                    c: mode == ReaderOnlineSearchEvidence.globalMode ? 0 : nil, s: "write_failed", h: "", v: input.2)
                if let bytes = try? JSONEncoder().encode(value), bytes.count <= 256 {
                    publish(String(decoding: bytes, as: UTF8.self), input.2)
                }
                return
            }
        }
    }
    private func generation(_ id: UUID, events input: [ReaderSearchTraceEvent]) -> Generation {
        let events = input.sorted { $0.sequence < $1.sequence }
        let contiguous = events.enumerated().allSatisfy { $0.element.sequence == UInt32($0.offset + 1) }
        let finished = events.filter { $0.stage == .generationFinished }.count == 1
        func balanced(_ start: ReaderSearchTraceEvent.Stage, _ end: ReaderSearchTraceEvent.Stage,
                      key: (ReaderSearchTraceEvent) -> String?) -> Bool {
            let a = events.filter { $0.stage == start }, b = events.filter { $0.stage == end }
            let x = a.compactMap(key), y = b.compactMap(key)
            return a.count == x.count && b.count == y.count && x.count == Set(x).count
                && y.count == Set(y).count && Set(x) == Set(y)
        }
        func request(_ e: ReaderSearchTraceEvent) -> String? { e.coreRequestID.map(String.init) }
        func host(_ e: ReaderSearchTraceEvent) -> String? {
            guard let r = e.coreRequestID, let h = e.hostOperationID else { return nil }; return "\(r):\(h)"
        }
        func http(_ e: ReaderSearchTraceEvent) -> String? {
            guard let h = host(e), let t = e.taskIdentifier, let a = e.transportAttempt else { return nil }; return "\(h):\(t):\(a)"
        }
        let httpStarts = events.filter { $0.stage == .httpTaskResumeAttempted }
        let httpCompletions = events.filter { $0.stage == .httpTaskCompleted }
        let httpMetrics = events.filter { $0.stage == .httpTaskMetricsCollected }
        let completionSequences = Dictionary(httpCompletions.compactMap { e in http(e).map { ($0, e.sequence) } },
                                             uniquingKeysWith: { first, _ in first })
        let metricsSequences = Dictionary(httpMetrics.compactMap { e in http(e).map { ($0, e.sequence) } },
                                          uniquingKeysWith: { first, _ in first })
        let httpOrdered = httpStarts.allSatisfy { start in
            guard let key = http(start), let completed = completionSequences[key],
                  let collected = metricsSequences[key] else { return false }
            return start.sequence < completed && start.sequence < collected
        }
        let metricsValid = httpMetrics.allSatisfy { e in
            guard let value = e.httpFetchSummary else { return false }
            let counts = [value.networkLoadCount, value.localCacheCount,
                          value.serverPushCount, value.unknownCount]
            return (0...64).contains(value.transactionCount) && counts.allSatisfy { $0 >= 0 }
                && counts.reduce(0, +) == value.transactionCount
        }
        let closed = balanced(.sourceAttemptStarted, .sourceAttemptFinished, key: { $0.sourceOrdinal.map(String.init) })
            && balanced(.coreSent, .coreObservationEnded, key: request)
            && balanced(.coreSent, .coreTerminal, key: request)
            && balanced(.hostOperationStarted, .hostOperationFinished, key: host)
            && balanced(.httpTaskResumeAttempted, .httpTaskCompleted, key: http)
            && balanced(.httpTaskResumeAttempted, .httpTaskMetricsCollected, key: http)
            && balanced(.webViewRunStarted, .webViewRunCompleted, key: host)
        let executionEnds = events.filter { $0.stage == .coreExecutionObservationEnded }
        let coreExecutionRetirementProven = events.contains { $0.stage == .coreSent }
            && balanced(.coreSent, .coreExecutionObservationStarted, key: request)
            && balanced(.coreExecutionObservationStarted, .coreExecutionObservationEnded, key: request)
            && executionEnds.allSatisfy { end in
                guard end.coreExecutionObservationOutcome == .retired,
                      let summary = end.coreExecutionSummary, summary.requestId == end.coreRequestID,
                      summary.isStrictlyRetired else { return false }
                let snapshots = events.filter { $0.stage == .coreExecutionSnapshotObserved && $0.coreRequestID == end.coreRequestID }
                return !snapshots.isEmpty && snapshots.allSatisfy { $0.coreExecutionSummary?.requestId == summary.requestId
                    && $0.coreExecutionSummary?.generation == summary.generation }
            }
        let starts = events.filter { $0.stage == .generationStarted }
        let expected = starts.first?.count ?? 0
        let attempts = events.filter { $0.stage == .sourceAttemptStarted }
        let allSources = expected > 0 && expected <= 2048 && attempts.count == expected
            && Set(attempts.compactMap(\.sourceOrdinal)) == Set((1...max(1, min(expected, 2048))).map(UInt32.init))
        let sourceBindingsWellFormed = attempts.allSatisfy { event in
            guard let binding = event.sourceBinding,
                  binding.contract == .sourceProjectionSHA256V1 else { return false }
            return binding.sha256.utf8.count == 64 && binding.sha256.utf8.allSatisfy {
                (48...57).contains($0) || (97...102).contains($0)
            }
        } && Set(attempts.compactMap { $0.sourceBinding?.sha256 }).count == attempts.count
        let transportAttempted = !httpStarts.isEmpty || events.contains { $0.stage == .webViewRunStarted }
        let incomplete = !contiguous || !finished || !closed || !coreExecutionRetirementProven || !httpOrdered || !metricsValid
            || starts.count != 1 || !allSources || !sourceBindingsWellFormed
            || events.contains { [.generationStopped, .traceLimitReached, .coreSendFailed,
                                  .httpTaskMetricsUnavailable].contains($0.stage) }
        return Generation(searchID: id, events: events, sequenceContiguous: contiguous,
            observerFinished: finished, observedCallsClosed: closed, coreExecutionRetirementProven: coreExecutionRetirementProven,
            sourceBindingsWellFormed: sourceBindingsWellFormed, transportAttempted: transportAttempted,
            httpNetworkLoadCount: httpMetrics.reduce(0) { $0 + ($1.httpFetchSummary?.networkLoadCount ?? 0) },
            httpLocalCacheCount: httpMetrics.reduce(0) { $0 + ($1.httpFetchSummary?.localCacheCount ?? 0) },
            incomplete: incomplete)
    }
    private func write(_ bytes: Data) throws {
        let manager = FileManager.default
        if directory == nil {
            let root = manager.temporaryDirectory.standardizedFileURL.resolvingSymlinksInPath()
                .appendingPathComponent((mode == ReaderOnlineSearchEvidence.switchMode ? "ReaderSwitchSearchTrace-" : "ReaderOnlineSearchTrace-") + runID,
                                        isDirectory: true)
            guard !manager.fileExists(atPath: root.path) else { throw CocoaError(.fileWriteFileExists) }
            try manager.createDirectory(at: root, withIntermediateDirectories: false)
            let owner = try JSONSerialization.data(withJSONObject: ["mode": mode, "runID": runID], options: [.sortedKeys])
            try owner.write(to: root.appendingPathComponent("owner.json"), options: .withoutOverwriting)
            directory = root; marker = owner
        }
        guard let directory, let marker else { throw CocoaError(.fileWriteUnknown) }
        let values = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink != true,
              directory.resolvingSymlinksInPath() == directory,
              try Data(contentsOf: directory.appendingPathComponent("owner.json")) == marker else {
            throw CocoaError(.fileWriteUnknown)
        }
        try bytes.write(to: directory.appendingPathComponent("trace.json"), options: [.atomic, .completeFileProtection])
    }
}
#endif

struct ReaderOnlineSwitchPanel: View {
    @ObservedObject var model: ReaderApplicationModel
    @ObservedObject var preferences: ReaderPreferences
    let session: ReaderActiveSession
    @StateObject private var state: ReaderOnlineWorkspaceModel
    @State private var discoveryPresentationID = UUID()
    @State private var candidateHost: ReaderSwitchCandidateHost
    @ObservedObject private var admission: ReaderSwitchCandidateAdmission
    #if DEBUG
    @ObservedObject private var searchEvidence: ReaderOnlineSearchEvidence
    #endif
    @FocusState private var queryFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    init(model: ReaderApplicationModel, preferences: ReaderPreferences, session: ReaderActiveSession) {
        self.model = model; self.preferences = preferences; self.session = session
        let cache = ReaderSwitchPresentationCache.shared
        _state = StateObject(wrappedValue: cache.state(for: session.book.id, initialQuery: session.book.title))
        let host = cache.candidateHost(for: session.book.id, initialQuery: session.book.title)
        _candidateHost = State(initialValue: host)
        _admission = ObservedObject(wrappedValue: host.admission)
        #if DEBUG
        _searchEvidence = ObservedObject(wrappedValue: cache.searchEvidence(for: session.book.id, initialQuery: session.book.title))
        #endif
    }
    var body: some View {
        let presentationID = discoveryPresentationID
        let context = ReaderSwitchCandidateAdmission.Context(book: session.book, sessionID: session.id, presentationID: presentationID)
        let admitted = admission.snapshot(for: context)
        let queryFocus = $queryFocused
        let dismissAction = dismiss
        VStack(spacing: 12) {
            HStack {
                Button("关闭") { queryFocused = false; dismiss() }.accessibilityIdentifier("online-switch-close")
                Spacer()
                #if DEBUG
                if searchEvidence.enabled { ownerTitle.accessibilityValue(searchEvidence.proof) }
                else { ownerTitle }
                #else
                ownerTitle
                #endif
                Spacer()
                Button(state.searching ? "停止" : "重新搜索") { if state.searching { state.stop() } else { state.researchCandidates() } }
            }.padding(.horizontal, 20)
            HStack { TextField("书名或作者", text: $state.query).readerField().focused($queryFocused); Button("搜索", action: state.researchCandidates) }.padding(.horizontal, 20)
            Text("当前：\(session.book.sourceName ?? state.sourceName(session.book.sourceId))").font(ReaderTypography.font(.caption)).foregroundStyle(ReaderPalette(scheme).muted)
            if state.searching { ProgressView("正在查找其他来源") }
            if !state.failures.isEmpty { Text("\(state.failures.count) 个来源未完成").font(ReaderTypography.font(.caption)) }
            ZStack {
                ReaderSwitchCandidateViewport(owner: candidateHost, state: state,
                    actions: model.actions, model: model, sessionID: session.id,
                    bookID: session.book.id, book: session.book, presentationID: presentationID,
                    clearQueryFocus: { queryFocus.wrappedValue = false }, dismissPanel: { dismissAction() })
                    .id(context)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Keep the cached native scroll graph while a fresh Core
                    // read is pending, without exposing its previous rows.
                    .opacity(admitted?.candidates.isEmpty == false ? 1 : 0)
                    .allowsHitTesting(admitted?.candidates.isEmpty == false)
                    .accessibilityHidden(admitted?.candidates.isEmpty != false)
                switch admission.presentationPhase(for: context) {
                case .failed(let message):
                    ReaderPageState(title: "候选来源核对未完成", detail: message,
                        actionTitle: "重试核对", action: admission.retry)
                case .inactive, .pending:
                    ReaderPageState(title: "正在核对候选来源", loading: true)
                case .ready:
                    if admitted?.candidates.isEmpty != false {
                        if state.searching { ReaderPageState(title: "正在查找其他来源", loading: true) }
                        else { emptyCandidates }
                    }
                }
            }
            ReaderOnlineSourceRefreshNotice(state: state)
            ReaderOperationStatus(owner: model.actions, scope: session.book.id)
                .accessibilityIdentifier("online-switch-outcome")
        }.padding(.vertical, 20).background(ReaderPalette(scheme).paper)
            .task(id: context) {
                guard !Task.isCancelled else { return }
                state.activateDiscoveryPresentation(presentationID)
                state.service = model.libraryService as? any ReaderOnlineServing
                admission.activate(book: session.book, sessionID: session.id,
                    presentationID: presentationID, service: model.libraryService)
                await state.refreshDiscoverySources(presentationID: presentationID)
            }
            .onDisappear {
                queryFocused = false
                candidateHost.endPresentation(presentationID)
                admission.retire(presentationID: presentationID)
                state.retireDiscoveryPresentation(presentationID)
            }
    }
    private var ownerTitle: some View {
        Text("切换书源").font(ReaderTypography.font(.controlHeader))
            .accessibilityIdentifier("online-switch-owner:\(model.actions.busy ? "busy" : model.actions.hasPending ? "pending" : "settled")")
    }
    @ViewBuilder private var emptyCandidates: some View {
        if state.sources.isEmpty && (state.sourceLoading || (!state.hasLoadedSources && state.sourceReadFailure == nil)) {
            if state.sourceLoadingIndicatorVisible {
                ReaderPageState(title: "正在加载书源", loading: true)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else if state.sources.allSatisfy({ !$0.enabled }) {
            ReaderPageState(title: state.sourceReadFailure == nil ? "还没有启用的书源" : "书源加载失败", detail: state.sourceReadFailure ?? "可在书源管理中启用书源，已有正文和阅读位置保留。", actionTitle: state.sourceReadFailure == nil ? nil : "重试") {
                let presentationID = discoveryPresentationID
                Task { await state.refreshDiscoverySources(presentationID: presentationID, showLoadingImmediately: true) }
            }
        } else if state.stopped {
            ReaderPageState(title: "查找已停止", detail: "已有正文和阅读位置保留，可重新搜索。", actionTitle: "重试未完成来源", action: state.retryIncompleteSources)
        } else if !state.failures.isEmpty {
            ReaderPageState(title: state.timings.isEmpty ? "查找来源失败" : "部分来源未完成", detail: "尚不能确认没有其他来源，已有正文和阅读位置保留。", actionTitle: "重试未完成来源", action: state.retryIncompleteSources)
        } else if !state.searched || state.timings.isEmpty {
            ReaderPageState(title: "尚未取得来源结果", detail: "已有正文和阅读位置保留，可重新搜索。", actionTitle: "重新搜索", action: state.researchCandidates)
        } else {
            ReaderPageState(title: "没有其他来源", detail: "已有正文和阅读位置保留，可重新搜索。", actionTitle: "重新搜索", action: state.researchCandidates)
        }
    }
}
