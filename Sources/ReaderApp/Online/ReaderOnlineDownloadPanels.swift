import SwiftUI
import UIKit

private enum ReaderDownloadStatusText {
    static func summary(_ status: ReaderDownloadStatus) -> String {
        "已完成 \(status.completedCount) · 缓存 \(status.cachedCount) · 失败 \(status.failedCount) · 暂停 \(status.pausedCount)"
    }

    static func state(_ state: ReaderDownloadChapterState) -> String {
        switch state {
        case .missing: return "未下载"; case .queued: return "排队中"; case .paused: return "已暂停"; case .inProgress: return "下载中"
        case .cached: return "阅读缓存"; case .completed: return "已完成"; case .failed: return "失败"; case .cancelled: return "已取消"
        }
    }
}

private struct ReaderDownloadReadIdentity: Hashable {
    let sourceID: String
    let bookID: String
    let sessionID: UUID?
    let chapterIndex: UInt32?
    let protectedChapters: [ReaderCachedChapterIdentity]

    init(book: ReaderBook, sessionID: UUID? = nil, chapterIndex: UInt32? = nil,
         protectedChapters: [ReaderCachedChapterIdentity]? = nil) {
        sourceID = book.sourceId; bookID = book.bookId
        self.sessionID = sessionID; self.chapterIndex = chapterIndex
        self.protectedChapters = protectedChapters ?? chapterIndex.map { [.init(book: book, chapterIndex: $0)] } ?? []
    }
}

private struct ReaderDownloadReadTaskIdentity: Hashable {
    let entity: ReaderDownloadReadIdentity
    let foreground: Bool
}

private struct ReaderDownloadReadSnapshot {
    let status: ReaderDownloadStatus
    let storage: ReaderStorageSummary?
}

private typealias ReaderDownloadPresentation = ReaderDownloadReadOwner<ReaderDownloadReadIdentity, ReaderDownloadReadSnapshot>

private extension ReaderDownloadReadOwner where Identity == ReaderDownloadReadIdentity, Value == ReaderDownloadReadSnapshot {
    @discardableResult
    func refresh(identity: ReaderDownloadReadIdentity, book: ReaderBook,
                 service: any ReaderDownloadServing, includeStorage: Bool = true) -> Task<Void, Never>? {
        // A full request retains its inventory demand if status-only hints
        // arrive while the current status read is still in flight.
        return invalidate(identity: identity, priority: includeStorage ? 1 : 0) { [weak self] publish in
            let status = try await service.readerDownloadStatus(book)
            try Task.checkCancellation()
            guard status.sourceId == identity.sourceID, status.bookId == identity.bookID else {
                throw ReaderLibraryError.invalidResponse("download status identity")
            }
            // Keep confirmed same-context inventory while reading status.
            let retainedStorage = self?.identity == identity ? self?.value?.storage : nil
            publish(ReaderDownloadReadSnapshot(status: status, storage: retainedStorage))
            if includeStorage {
                // Do not hold the status lane while inventory awaits Core.
                // Its transform merges with the latest status at publication.
                self?.invalidateSupplement(identity: identity) {
                    let storage = try await service.readerStorageSummary(protected: identity.protectedChapters)
                    try Task.checkCancellation()
                    return { current in ReaderDownloadReadSnapshot(status: current.status, storage: storage) }
                }
            }
        }
    }
}

/// Shelf access does not create a reading session or request chapter content.
struct ReaderOnlineDownloadSummaryPanel: View {
    let book: ReaderBook
    let service: any ReaderDownloadServing
    @StateObject private var presentation = ReaderDownloadPresentation()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    private var readIdentity: ReaderDownloadReadIdentity { .init(book: book) }
    private var status: ReaderDownloadStatus? { presentation.identity == readIdentity ? presentation.value?.status : nil }
    private var failure: String? {
        presentation.identity == readIdentity ? presentation.failure : nil
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Button("关闭") { presentation.retire(); dismiss() }
                    .accessibilityIdentifier("online-download-summary-close")
                Spacer()
                Text("下载状态").font(ReaderTypography.font(.controlHeader))
                Spacer()
                Button(presentation.loading ? "正在刷新" : "刷新") { refresh() }
                    .disabled(presentation.loading || phase != .active)
                    .accessibilityIdentifier("online-download-summary-refresh")
            }.padding(.horizontal, 20)
            if let failure {
                ReaderPageState(title: status == nil ? "下载状态不可用" : "下载状态刷新未完成",
                                detail: failure, actionTitle: "重试") { refresh() }
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let status {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        Text(book.title).font(ReaderTypography.font(.controlHeader))
                            .accessibilityIdentifier("online-download-summary-title:" + book.id)
                        Text("书源：" + (book.sourceName ?? book.sourceId)).font(ReaderTypography.font(.caption))
                            .accessibilityIdentifier("online-download-summary-source:" + book.id)
                        Text(ReaderDownloadStatusText.summary(status)).font(ReaderTypography.font(.caption))
                            .accessibilityIdentifier("online-download-summary:" + book.id)
                        ForEach(status.chapters) { chapter in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(chapter.displayTitle ?? chapter.title)
                                    ReaderChapterSourceLabel(isVip: chapter.isVip, isPay: chapter.isPay)
                                    Spacer()
                                    Text(ReaderDownloadStatusText.state(chapter.state))
                                        .accessibilityIdentifier("online-download-summary-state:" + book.id + ":" + String(chapter.chapterIndex))
                                }
                                Text("尝试 \(chapter.attempts) / \(chapter.maxAttempts)")
                                    .accessibilityIdentifier("online-download-summary-attempts:" + book.id + ":" + String(chapter.chapterIndex))
                                if let error = chapter.lastError { Text(error) }
                            }.font(ReaderTypography.font(.caption)).padding(.vertical, 8)
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("online-download-summary-chapter:" + book.id + ":" + String(chapter.chapterIndex))
                            Divider()
                        }
                    }.padding(20)
                }.accessibilityIdentifier("online-download-summary-scroll")
            } else if failure == nil {
                ReaderPageState(title: "正在加载下载状态", loading: true)
            }
        }.padding(.vertical, 20)
            .task(id: ReaderDownloadReadTaskIdentity(entity: readIdentity, foreground: phase == .active)) {
                guard !Task.isCancelled, phase == .active else { return }
                presentation.activate(identity: readIdentity)
                refresh()
            }
            .onChange(of: phase) { _, value in
                if value != .active { presentation.retire() }
            }
            .onDisappear { presentation.retire() }
    }

    private func refresh() {
        guard phase == .active else { return }
        presentation.refresh(identity: readIdentity, book: book, service: service, includeStorage: false)
    }
}

struct ReaderOnlineDownloadPanel: View {
    /// A presentation location, never a queued task or an operation result.
    private struct ControlTarget {
        let entity: ReaderDownloadReadIdentity
        let chapterIndex: UInt32
    }
    @ObservedObject var model: ReaderApplicationModel
    let book: ReaderBook
    private let retainedSession: ReaderActiveSession?
    private let taskOnly: Bool
    private let closeAction: (() -> Void)?
    @State private var presentationActive = true
    @State private var chapterAnchor: UInt32?
    @Binding private var retainedChapterAnchor: UInt32?
    @StateObject private var downloadActions: ReaderDownloadControlOwner
    @StateObject private var confirmation = ReaderNativeAlertOwner()
    @StateObject private var presentation = ReaderDownloadPresentation()
    @State private var start = "1"
    @State private var end = "1"
    @State private var failure: String?
    @State private var selected = Set<UInt32>()
    @State private var updatingCatalog = false
    @State private var catalogFeedback: String?
    @State private var batchFeedback: String?
    @State private var catalogGeneration = UUID()
    @State private var catalogTask: Task<Void, Never>?
    @State private var controlTarget: ControlTarget?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    init(model: ReaderApplicationModel, session: ReaderActiveSession) {
        self.model = model
        self.book = session.book
        self.retainedSession = session
        self.taskOnly = false
        self.closeAction = nil
        _retainedChapterAnchor = .constant(nil)
        _downloadActions = StateObject(wrappedValue: ReaderDownloadControlOwner(
            pendingChecker: { [weak actions = model.actions] id in
                guard let checker = actions?.pendingChecker else { return nil }
                return await checker(id)
            }
        ))
    }

    init(model: ReaderApplicationModel, book: ReaderBook,
         downloadActions: ReaderDownloadControlOwner,
         chapterAnchor: Binding<UInt32?> = .constant(nil), close: @escaping () -> Void) {
        self.model = model; self.book = book
        retainedSession = nil; taskOnly = true; closeAction = close
        _downloadActions = StateObject(wrappedValue: downloadActions)
        _retainedChapterAnchor = chapterAnchor
    }

    /// The global route has no fallback session. The session initializer keeps
    /// its actual retained session only for the lifetime of that presentation
    /// (including the existing isolated native cleanup host).
    private var protectedSession: ReaderActiveSession? {
        model.reader ?? (presentationActive ? retainedSession : nil)
    }
    private var matchingSession: ReaderActiveSession? {
        guard let session = protectedSession,
              session.book.sourceId.utf8.elementsEqual(book.sourceId.utf8),
              session.book.bookId.utf8.elementsEqual(book.bookId.utf8) else { return nil }
        return session
    }
    private var protectedChapters: [ReaderCachedChapterIdentity] {
        protectedSession.map { [.init(book: $0.book, chapterIndex: $0.content.chapterIndex)] } ?? []
    }
    private func isCurrentChapter(_ chapter: UInt32) -> Bool {
        matchingSession?.content.chapterIndex == chapter
    }
    private var canUpdateCatalog: Bool {
        guard let retainedSession, let current = model.reader else { return false }
        return current.id == retainedSession.id && matchingSession?.id == current.id
    }
    private var taskChapters: [ReaderDownloadChapter] {
        guard let status else { return [] }
        return taskOnly ? status.chapters.filter { [.queued, .inProgress, .paused, .completed, .failed, .cancelled].contains($0.state) } : status.chapters
    }
    private var readingPresentationVisible: Bool { !taskOnly || model.reader == nil }

    private var service: (any ReaderDownloadServing)? { model.libraryService as? any ReaderDownloadServing }
    private var readIdentity: ReaderDownloadReadIdentity {
        .init(book: book, sessionID: matchingSession?.id, chapterIndex: matchingSession?.content.chapterIndex, protectedChapters: protectedChapters)
    }
    private var snapshot: ReaderDownloadReadSnapshot? {
        presentation.identity == readIdentity ? presentation.value : nil
    }
    private var status: ReaderDownloadStatus? { snapshot?.status }
    private var visibleControlChapter: ReaderDownloadChapter? {
        guard let status else { return nil }
        if let controlTarget, controlTarget.entity == readIdentity {
            return taskChapters.first { $0.chapterIndex == controlTarget.chapterIndex }
        }
        // Opening management during existing work still exposes an actual
        // live chapter. Explicit download/control input then fixes its target.
        return status.chapters.last { [.queued, .inProgress, .paused].contains($0.state) }
    }
    private var displayFailure: String? {
        failure ?? (presentation.identity == readIdentity ? presentation.failure : nil)
    }
    var body: some View {
        VStack(spacing: 14) {
            HStack { Button(taskOnly ? "返回" : "关闭") { presentation.retire(); presentationActive = false; if let closeAction { closeAction() } else { dismiss() } }.accessibilityIdentifier("online-download-close"); Spacer(); Text("下载管理").font(ReaderTypography.font(.controlHeader)); Spacer(); Button("刷新") { Task { await refresh() } }.disabled(phase != .active) }.padding(.horizontal, 20)
            if canUpdateCatalog {
                Button(updatingCatalog ? "正在取得目录" : "更新在线目录") { updateCatalog() }.disabled(model.actions.hasPending || updatingCatalog)
                    .accessibilityIdentifier("online-update-catalog")
            }
            if let catalogFeedback { Text(catalogFeedback).font(ReaderTypography.font(.caption)).accessibilityIdentifier("online-catalog-feedback") }
            if let status {
                let controlChapter = visibleControlChapter
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        Text(book.title).font(ReaderTypography.font(.controlHeader))
                            .accessibilityIdentifier("online-download-book-identity:" + ReaderDownloadBookCursor(sourceId: book.sourceId, bookId: book.bookId).accessibilityKey)
                        Text(book.sourceName ?? book.sourceId).font(ReaderTypography.font(.caption))
                        Text(ReaderDownloadStatusText.summary(status)).font(ReaderTypography.font(.caption))
                        if !taskOnly {
                        HStack { TextField("起章", text: $start).keyboardType(.numberPad).readerField(); Text("至"); TextField("末章", text: $end).keyboardType(.numberPad).readerField(); Button("下载") { downloadRange() } }
                        HStack { Button("整本下载") { download(0..<status.chapterCount) }; Spacer(); Button("下载所选") { downloadSelected() }.disabled(selected.isEmpty).accessibilityIdentifier("online-download-selected") }.disabled(model.actions.hasPending)
                        }
                        // Relocate this one original row beside the download input;
                        // the canonical list below omits it, so every AX ID is unique.
                        if let chapter = controlChapter { chapterRow(chapter) }
                        if let batchFeedback { Text(batchFeedback).font(ReaderTypography.font(.caption)) }
                        Text("阅读前后章缓存与主动下载分别记账。清理自动缓存保留已完成下载及当前章。").font(ReaderTypography.font(.caption))
                        if let storage = snapshot?.storage {
                            Text("可清理自动正文 \(ByteCountFormatter.string(fromByteCount: Int64(clamping: storage.cleanableBytes), countStyle: .file))").font(ReaderTypography.font(.caption))
                            Button("清理自动缓存") { confirmation.confirm("清理自动缓存？", message: "保留当前章和已完成下载；书架、阅读位置及原书不变。", actionTitle: "清理") { cleanup() } }.disabled(model.actions.hasPending)
                        }
                        if let result = downloadActions.cleanupResult, result.scope == book.id {
                            ReaderPageState(title: result.title, detail: result.detail)
                                .accessibilityIdentifier("online-cache-cleanup-result")
                        }
                        ForEach(taskChapters.filter { $0.chapterIndex != controlChapter?.chapterIndex }) { chapter in
                            chapterRow(chapter)
                        }
                    }.padding(20).scrollTargetLayout()
                }.scrollPosition(id: taskOnly ? $retainedChapterAnchor : $chapterAnchor, anchor: .top).accessibilityIdentifier("online-download-scroll")
            } else { ReaderPageState(title: displayFailure == nil ? "正在加载下载状态" : "下载状态不可用", detail: displayFailure ?? "", loading: displayFailure == nil) }
            if let displayFailure, status != nil { ReaderPageState(title: "下载管理未完成", detail: displayFailure).padding(.horizontal, 20) }
            ReaderOperationStatus(owner: model.actions, scope: book.id)
            ReaderOperationStatus(owner: downloadActions.resumeActions, scope: book.id)
            ReaderOperationStatus(owner: downloadActions.controlActions, scope: book.id)
        }.padding(.vertical, 20).readerConfirmation(confirmation)
            .task(id: ReaderDownloadReadTaskIdentity(entity: readIdentity, foreground: phase == .active && readingPresentationVisible)) {
                guard readingPresentationVisible else { presentation.retire(); return }
                guard !Task.isCancelled, presentationActive, phase == .active, let service else { return }
                let identity = readIdentity
                // Register before the first read can expose the download input.
                let invalidations = await service.downloadStatusInvalidations(for: book)
                guard !Task.isCancelled, presentationActive, phase == .active, readingPresentationVisible else { return }
                presentation.activate(identity: identity)
                let invalidationTask = Task { @MainActor in
                    for await invalidation in invalidations {
                        guard !Task.isCancelled, phase == .active, readingPresentationVisible else { return }
                        guard invalidation.sourceID == identity.sourceID,
                              invalidation.bookID == identity.bookID else { continue }
                        // Any original operation for this entity may invalidate
                        // its status; the hint never confirms an action or state.
                        presentation.refresh(identity: identity, book: book,
                                             service: service, includeStorage: false)
                    }
                }
                defer { invalidationTask.cancel() }
                await refresh()
                while !Task.isCancelled { try? await Task.sleep(nanoseconds: 2_000_000_000); if !Task.isCancelled { await refresh() } }
            }
            .onChange(of: status?.chapterCount) { _, count in
                if end == "1", let count { end = String(count) }
            }
            .onChange(of: phase) { value in if value != .active { presentation.retire(); cancelCatalogRead() } }
            .onAppear { presentationActive = true }
            .onDisappear { presentationActive = false; presentation.retire(); cancelCatalogRead(); downloadActions.retireStorageCleanupPresentation() }
    }
    @ViewBuilder private func chapterRow(_ chapter: ReaderDownloadChapter) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if taskOnly { Text(chapter.displayTitle ?? (chapter.title.isEmpty ? "第 \(UInt64(chapter.chapterIndex) + 1) 章" : chapter.title)) } else {
                Toggle(isOn: Binding(get: { selected.contains(chapter.chapterIndex) }, set: { value in if value { selected.insert(chapter.chapterIndex) } else { selected.remove(chapter.chapterIndex) } })) { Text(chapter.displayTitle ?? chapter.title) }.toggleStyle(.button)
                    .accessibilityIdentifier("online-download-select:" + book.id + ":" + String(chapter.chapterIndex))
                }
                ReaderChapterSourceLabel(isVip: chapter.isVip, isPay: chapter.isPay)
                Spacer(); Text(ReaderDownloadStatusText.state(chapter.state)).font(ReaderTypography.font(.caption))
                    .accessibilityIdentifier("online-download-state:" + book.id + ":" + String(chapter.chapterIndex))
            }
            Text("尝试 \(chapter.attempts) / \(chapter.maxAttempts)").font(ReaderTypography.font(.caption))
                .accessibilityIdentifier("online-download-attempts:" + book.id + ":" + String(chapter.chapterIndex))
            if isCurrentChapter(chapter.chapterIndex) { Text("当前阅读章").font(ReaderTypography.font(.caption)) }
            if let error = chapter.lastError { Text(error).font(ReaderTypography.font(.caption))
                .accessibilityIdentifier("online-download-error:" + book.id + ":" + String(chapter.chapterIndex)) }
            HStack {
                if [.queued, .inProgress].contains(chapter.state) {
                    Button("暂停") { task(chapter, action: .pause) }
                        .disabled(!downloadActions.canControl)
                        .accessibilityIdentifier("online-download-pause:" + book.id + ":" + String(chapter.chapterIndex))
                }
                if [.paused, .failed, .cancelled].contains(chapter.state) {
                    Button(chapter.state == .failed ? "重试" : "继续") { task(chapter, action: .resume) }
                        .disabled(!downloadActions.canResume)
                        .accessibilityIdentifier("online-download-resume:" + book.id + ":" + String(chapter.chapterIndex))
                }
                if [.queued, .inProgress, .paused].contains(chapter.state) {
                    Button("取消任务") { task(chapter, action: .cancel) }
                        .disabled(!downloadActions.canControl)
                        .accessibilityIdentifier("online-download-cancel:" + book.id + ":" + String(chapter.chapterIndex))
                }
                if !isCurrentChapter(chapter.chapterIndex),
                   [.cached, .completed, .failed, .cancelled, .paused].contains(chapter.state) {
                    Button("清除此章下载") {
                        confirmation.confirm("清除此章下载？", message: "删除此章缓存正文、下载任务及对应图片副本。书架、目录和阅读位置保留。", actionTitle: "清除") {
                            clearChapter(chapter)
                        }
                    }
                    .disabled(!downloadActions.canClear)
                }
            }.font(ReaderTypography.font(.caption))
        }.padding(.vertical, 8).id(chapter.chapterIndex)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("online-download-attempt:" + book.id + ":" + String(chapter.chapterIndex) + ":" + String(chapter.attempts))
        Divider()
    }
    private func refresh() async {
        guard !Task.isCancelled, presentationActive, phase == .active, readingPresentationVisible, let service else { return }
        if let request = presentation.refresh(identity: readIdentity, book: book, service: service) {
            failure = nil
            await request.value
        }
    }
    private func updateCatalog() {
        guard !updatingCatalog, canUpdateCatalog, let session = model.reader, model.libraryService is any ReaderOnlineServing else { return }
        let generation = UUID(); catalogGeneration = generation
        updatingCatalog = true; catalogFeedback = nil; failure = nil
        catalogTask = Task {
            do {
                let detail = try await model.refreshOnlineCatalog(sessionID: session.id, bookID: book.id)
                try Task.checkCancellation()
                guard catalogGeneration == generation else { return }
                catalogFeedback = "已取得目录，共 \(detail.chapters.count) 章"
                await refresh()
            } catch is CancellationError { } catch {
                guard !Task.isCancelled, catalogGeneration == generation else { return }
                failure = error.localizedDescription
            }
            guard catalogGeneration == generation else { return }
            updatingCatalog = false; catalogTask = nil
        }
    }
    private func cancelCatalogRead() {
        catalogTask?.cancel(); catalogTask = nil; catalogGeneration = UUID(); updatingCatalog = false
    }
    private func downloadRange() {
        guard let lower = UInt32(start), let upper = UInt32(end), lower > 0, upper >= lower, let status, upper <= status.chapterCount else { failure = "请输入目录范围内的起止章节"; return }
        download((lower - 1)..<upper)
    }
    private func download(_ range: Range<UInt32>) {
        guard let service, !range.isEmpty, !model.actions.hasPending else { return }
        let target = ControlTarget(entity: readIdentity, chapterIndex: range.upperBound - 1)
        failure = nil
        Task {
            _ = await model.actions.perform("下载章节", scope: book.id) { id in
                controlTarget = target
                _ = try await service.downloadChapters(book, range: range, operationID: id)
            }
            await refresh()
        }
    }
    private func downloadSelected() {
        guard let service else { return }; let indexes = selected.sorted()
        Task {
            var completed = 0
            for index in indexes where index < UInt32.max {
                // Each accepted chapter has its own real operation owner.
                // Stop at an unresolved write and retain the remaining selection.
                let confirmed = await model.actions.perform("下载所选章节", scope: book.id) { id in
                    controlTarget = ControlTarget(entity: readIdentity, chapterIndex: index)
                    _ = try await service.downloadChapters(book, range: index..<(index + 1), operationID: id)
                }
                guard confirmed else {
                    batchFeedback = "已处理 \(completed) 章，其余 \(indexes.count - completed) 章未完成；所选章节保留。"
                    await refresh(); return
                }
                completed += 1
            }
            batchFeedback = "已处理 \(completed) 章，具体完成或失败状态见下方列表。"
            await refresh()
        }
    }
    private enum TaskAction { case pause, resume, cancel }
    private func task(_ chapter: ReaderDownloadChapter, action: TaskAction) {
        guard let service else { return }
        let target = ControlTarget(entity: readIdentity, chapterIndex: chapter.chapterIndex)
        Task {
            let operation: (String) async throws -> Void = { id in
                controlTarget = target
                switch action {
                case .pause: _ = try await service.pauseDownload(book, chapterIndex: chapter.chapterIndex, operationID: id)
                case .resume: _ = try await service.resumeDownload(book, chapterIndex: chapter.chapterIndex, operationID: id)
                case .cancel: _ = try await service.cancelDownload(book, chapterIndex: chapter.chapterIndex, operationID: id)
                }
            }
            switch action {
            case .resume: _ = await downloadActions.performResume(scope: book.id, action: operation)
            case .pause, .cancel: _ = await downloadActions.performControl(scope: book.id, action: operation)
            }
            await refresh()
        }
    }
    private func cleanup() {
        guard let service else { return }
        let presentationID = downloadActions.cleanupPresentationID
        // Freeze the actual global reader tuple at confirmation, before any
        // asynchronous dispatch. Retries retain these original parameters.
        let protection = protectedChapters
        Task { _ = await model.actions.perform("清理缓存", scope: book.id) { id in
            downloadActions.beginStorageCleanup(operationID: id, scope: book.id, presentationID: presentationID)
            let result = try await service.cleanupReaderStorage(retained: [], protected: protection, operationID: id)
            downloadActions.receiveStorageCleanupReceipt(result, operationID: id, scope: book.id, presentationID: presentationID)
        }; await refresh() }
    }
    private func clearChapter(_ chapter: ReaderDownloadChapter) {
        guard let service, !isCurrentChapter(chapter.chapterIndex) else { return }
        Task {
            guard !isCurrentChapter(chapter.chapterIndex) else { return }
            _ = await downloadActions.performClear(scope: book.id) { id in
                try await service.clearDownloadedChapter(book, chapterIndex: chapter.chapterIndex, operationID: id)
            }
            await refresh()
        }
    }
}
