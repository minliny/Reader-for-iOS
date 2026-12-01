import ReaderCoreBridge
import ReaderDesign
import ReaderHost
import SwiftUI
import UIKit

struct ReadingScreen: View {
    let book: BookshelfEntryData
    let chapters: [BookTocEntryData]
    let original: LocalBookOriginalData?
    let files: FileAndAssetHost
    let startChapter: Int64?
    let onlineContext: OnlineReadingContext?
    let onExit: () async -> Void
    @State var model: ReadingSessionCoordinator
    @State private var renderer: ReadingRenderState
    @State private var controls = ReadingControls.hidden
    @State private var speech = ReadingSpeechInteraction()
    @State var sheet: Sheet?
    @State private var shareItem: ReaderShareSheetItem?
    @State private var showingOnlineTools = false
    @State var onlineRecovery = OnlineReaderRecovery()
    @State var failedChapter: FailedOnlineChapter?
    @AppStorage("reader.paper") private var paper = ReaderPaper.all[0].id
    @AppStorage("reader.fontSize") private var font = ReaderDesignMetrics.readerBody.fontSize
    @AppStorage("reader.lineSpacing") private var spacing = ReaderDesignMetrics.readerBody.lineHeight / ReaderDesignMetrics.readerBody.fontSize
    @AppStorage("reader.letterSpacing") private var tracking = 0.0
    @AppStorage("reader.readingMode") private var mode = ReadingMode.pages
    @AppStorage("reader.keepAwake") private var keepAwake = false
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    enum Sheet: String, Identifiable {
        case directory, bookmarks, sourceSwitch, downloads
        var id: String { rawValue }
    }

    init(book: BookshelfEntryData, chapters: [BookTocEntryData], original: LocalBookOriginalData?,
         runtime: CoreRuntimeActor, files: FileAndAssetHost, startChapter: Int64?,
         session: ReadingSessionCoordinator? = nil, renderer: ReadingRenderState = ReadingRenderState(),
         onlineContext: OnlineReadingContext? = nil, onExit: @escaping () async -> Void) {
        self.book = book
        self.chapters = chapters
        self.original = original
        self.files = files
        self.startChapter = startChapter
        self.onlineContext = onlineContext
        self.onExit = onExit
        _model = State(initialValue: session ?? ReadingSessionCoordinator(runtime: runtime))
        _renderer = State(initialValue: renderer)
    }

    private var preferences: ReadingPreferences {
        .init(paperId: paper, fontSize: min(48, max(12, font)), lineSpacing: min(2.6, max(1, spacing)),
              letterSpacing: min(4, max(0, tracking)), mode: mode)
    }

    var body: some View {
        ReadingPage(state: pageUiState, send: handlePageIntent) {
            if let chapter = model.chapter {
                readingSurface(chapter, preferences: preferences)
            }
        } readingOverlay: {
            ReadingSpeechOverlay(model: model, interaction: speech)
        }
        .navigationTitle(model.onlineBook?.title ?? book.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(preferences.paper.statusBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(preferences.paper.systemStatusBarScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { shareMenu }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .directory:
                if onlineContext != nil, let book = model.onlineBook {
                    OnlineDirectorySheet(book: book, online: .init(runtime: model.runtime),
                        selected: model.chapter?.index, refresh: { await model.refreshOnlineDirectory() },
                        onSelect: chooseOnlineDirectoryItem)
                } else {
                    DirectorySheet(chapters: chapters, selected: model.chapter?.index) { choose($0) }
                }
            case .sourceSwitch:
                if let onlineContext, let book = model.onlineBook {
                    OnlineSourceSwitchSheet(book: book, session: onlineContext.session, onChoose: switchSource)
                }
            case .downloads:
                if let onlineContext, let book = model.onlineBook {
                    NavigationStack {
                        DownloadManagementScreen(session: onlineContext.session, book: book)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) { Button("关闭") { self.sheet = nil } }
                            }
                    }
                }
            case .bookmarks:
                BookmarkSheet(bookmarks: model.bookmarks, onAdd: addBookmark, onJump: {
                    choose($0.chapterIndex, bookmark: $0)
                }, onDelete: { bookmark in Task { await model.deleteBookmark(bookmark) } })
            }
        }
        .sheet(item: $shareItem) { item in
            ReaderSystemShareSheet(file: item.file)
        }
        .confirmationDialog("在线阅读操作", isPresented: $showingOnlineTools, titleVisibility: .visible) {
            Button("刷新正文", systemImage: ReaderIconRegistry.refresh.systemName ?? "arrow.clockwise") {
                Task {
                    await sampleSurface()
                    if await model.refreshOnlineChapter() {
                        model.feedback("正文已刷新", key: "online-body-refreshed")
                    } else if model.chapter != nil {
                        model.feedback("正文刷新失败，已保留当前内容和位置", key: "online-body-refresh-failed")
                    }
                }
            }
            .disabled(model.chapter == nil || failedChapter != nil)
            .accessibilityIdentifier("m2-reader-refresh-body")
            Button("在线目录", systemImage: ReaderIconRegistry.directory.systemName ?? "list.bullet") {
                sheet = .directory
            }
            .accessibilityIdentifier("m2-reader-directory")
            Button("换源") {
                guard onlineRecovery.operation == nil else { return }
                sheet = .sourceSwitch
            }
            .disabled(model.chapter == nil || onlineRecovery.operation != nil || failedChapter != nil)
            .accessibilityIdentifier("m2-reader-switch")
            Button("下载", systemImage: ReaderIconRegistry.download.systemName ?? "arrow.down.to.line") {
                sheet = .downloads
            }
            .accessibilityIdentifier("m2-reader-downloads")
        }
        .task {
            if let onlineContext {
                await beginOnline(onlineContext)
            } else {
                await model.begin(book: book, chapters: chapters, original: original, files: files, startChapter: startChapter)
            }
        }
        .onAppear {
            model.frontmost = true
            UIApplication.shared.isIdleTimerDisabled = keepAwake
        }
        .onDisappear {
            model.frontmost = false
            model.toast.dismiss()
            speech.retirePresentation()
            model.speechSession?.retire()
            UIApplication.shared.isIdleTimerDisabled = false
            Task {
                await sampleSurface()
                await model.drain()
                model.retirePage()
                await renderer.retire()
                await onExit()
            }
        }
        .onChange(of: model.generation) { _, _ in speech.retirePresentation() }
        .onChange(of: keepAwake) { _, value in UIApplication.shared.isIdleTimerDisabled = value }
        .onChange(of: sheet) { _, value in
            model.frontmost = value == nil
            if value != nil { model.toast.dismiss() }
        }
        .onChange(of: phase, initial: true) { _, value in
            model.sceneActive = value == .active
            if value == .background {
                model.toast.dismiss()
                drainInBackground()
            }
        }
    }

    private var pageUiState: ReadingPageUiState {
        let progress = model.currentChapterPosition
        let recovery: ReadingRecoveryUiState?
        if let operation = onlineRecovery.operation {
            recovery = ReadingRecoveryUiState(
                title: "换源待核对",
                message: "请核对上次换源记录，未完成时将恢复原书源和位置。",
                generation: operation.generation,
                action: onlineRecovery.verifying
                    ? nil
                    : ReaderRecoveryAction(title: "核对并恢复", generation: operation.generation),
                available: phase == .active && sheet == nil
            )
        } else if let value = model.recovery {
            recovery = ReadingRecoveryUiState(
                title: value.title,
                message: value.message,
                generation: value.generation,
                action: value.action,
                available: phase == .active && sheet == nil
            )
        } else {
            recovery = nil
        }
        return ReadingPageUiState(
            title: model.chapter?.title ?? book.title,
            subtitle: "\(model.chapter?.title ?? "当前章节") · \(book.sourceId == "local" ? "本地书籍" : (book.sourceName ?? "在线书源"))",
            chapterTitle: model.chapter?.title,
            chapterNumber: progress?.number,
            chapterCount: progress?.count,
            preferences: preferences,
            controls: controls,
            speechAvailable: model.canStartSpeech,
            sourceEnabled: onlineContext != nil,
            hasChapter: model.chapter != nil,
            onlineToolsSourceName: onlineContext == nil ? nil : model.onlineBook?.displaySource,
            page: model.pageState,
            toast: phase == .active && sheet == nil ? model.toast.message : nil,
            recovery: recovery,
            unavailable: failedChapter.map {
                ReadingUnavailableUiState(index: $0.index, title: $0.title)
            },
            foregroundOccupied: sheet != nil
        )
    }

    private func readingSurface(
        _ chapter: ReadingChapter,
        preferences: ReadingPreferences
    ) -> some View {
        GeometryReader { geometry in
            ReadingChapterSurface(
                chapter: chapter,
                preferences: preferences,
                model: model,
                renderer: renderer,
                onTap: tap
            )
            .id(chapter.generation)
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
                let intent = GestureArbiter().drag(
                    start: value.startLocation,
                    translation: value.translation,
                    width: geometry.size.width,
                    mode: preferences.mode
                )
                switch intent {
                case .next:
                    turn(1)
                case .previous:
                    turn(-1)
                case .none, .systemBack:
                    break
                }
            })
        }
    }

    private func handlePageIntent(_ intent: ReadingPageIntent) {
        switch intent {
        case .back:
            dismiss()
        case .source:
            if onlineContext != nil { sheet = .sourceSwitch }
        case .more:
            if onlineContext != nil {
                showingOnlineTools = true
            } else {
                sheet = .directory
            }
        case .control(let action):
            act(action)
        case .retry(let generation):
            guard generation == model.generation else { return }
            Task { await model.reopen(startChapter: startChapter) }
        case .recover(let generation, let action):
            guard phase == .active, sheet == nil else { return }
            if onlineRecovery.operation != nil {
                verifyOnlineRecovery(expected: generation, action: action)
            } else {
                Task { await model.verifyPosition(expected: generation, action: action) }
            }
        case .retryUnavailableChapter:
            retryUnavailableChapter()
        case .retainCurrentChapter:
            failedChapter = nil
        }
    }

    private func verifyOnlineRecovery(expected: Int, action: Int) {
        Task {
            do {
                if let entry = try await onlineRecovery.verify(
                    expected: expected,
                    action: action,
                    online: .init(runtime: model.runtime)
                ) {
                    await model.adoptRecoveredOnlineBook(entry)
                    onlineContext?.onBookChanged(.init(shelfBook: entry))
                    failedChapter = nil
                }
            } catch {
                model.feedback(
                    "暂时无法确认原换源记录，仍可重新核对",
                    key: "source-switch-recovery-failed"
                )
            }
        }
    }

    private func retryUnavailableChapter() {
        guard let failure = failedChapter else { return }
        if let target = failure.target {
            Task {
                do {
                    try await chooseOnlineDirectoryItem(
                        target,
                        index: failure.index,
                        title: failure.title
                    )
                } catch {
                    model.feedback("请刷新目录后重新打开该章节", key: "offline-target-retry")
                }
            }
        } else {
            choose(failure.index)
        }
    }

    private func tap() {
        guard sheet == nil else { return }
        setControls(controls == .hidden ? .quick : .hidden)
    }

    func setControls(_ state: ReadingControls) {
        let millis = reduceMotion ? ReaderDesignMetrics.reducedMotionFadeMillis :
            (state == .hidden ? ReaderDesignMetrics.navigationPopMillis : ReaderDesignMetrics.navigationPushMillis)
        withAnimation(.easeInOut(duration: Double(millis) / 1000)) { controls = state }
    }

    private func act(_ action: ReadingControlAction) {
        switch action {
        case .dismiss: setControls(.hidden)
        case .expand: setControls(.full)
        case .quick: setControls(.quick)
        case .directory: sheet = .directory
        case .bookmarks:
            sheet = .bookmarks
            Task { await model.reloadBookmarks() }
        case .addBookmark: addBookmark()
        case .previous: if let chapter = model.neighboringChapter(-1) { choose(chapter) }
        case .next: if let chapter = model.neighboringChapter(1) { choose(chapter) }
        case .speech:
            setControls(.hidden)
            Task {
                await sampleSurface()
                await speech.openOrStart(model)
            }
        case .size(let delta): font = min(48, max(12, font + delta))
        case .spacing(let delta): spacing = min(2.6, max(1, spacing + delta))
        case .tracking(let delta): tracking = min(4, max(0, tracking + delta))
        case .paper(let value): paper = value
        case .mode(let value): mode = value
        }
    }

    private func turn(_ direction: Int) {
        guard controls == .hidden else { return }
        Task {
            if await renderer.selection() { return }
            if let text = renderer.text, text.turn(direction) { return }
            if let ebook = renderer.ebook, (try? await ebook.moveViewport(direction)) == true {
                await sampleSurface()
                return
            }
            if let next = model.neighboringChapter(direction) { choose(next) }
        }
    }

    func choose(_ index: Int64, bookmark: BookmarkData? = nil) {
        sheet = nil
        setControls(.hidden)
        Task {
            await sampleSurface()
            await model.chooseChapter(index, bookmark: bookmark)
            if onlineContext != nil, model.onlineUnavailableChapter == index {
                failedChapter = .init(index: index, title: model.onlineChapterTitle(index), target: nil)
            } else if model.chapter?.index == index {
                failedChapter = nil
            }
        }
    }

    func sampleSurface() async {
        let generation = model.generation
        if let measured = await renderer.position() { model.measured(measured, expected: generation) }
    }

    private func addBookmark() {
        Task {
            await sampleSurface()
            await model.addBookmark()
        }
    }

    private var shareMenu: some View {
        Menu {
            Button("分享选中文字") { Task { await shareSelection() } }
            Button("分享书讯") { Task { await share(.bookNews) } }
            if original != nil {
                Button("分享原书") { Task { await share(.original) } }
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("分享")
        .accessibilityIdentifier("reader-share")
    }

    private func shareSelection() async {
        guard let text = await renderer.selectedText(),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            model.toast.show(message: "请先长按选择文字", key: "share-selection",
                             feedbackEnabled: model.frontmost, sceneActive: model.sceneActive)
            return
        }
        await share(.selection(text))
    }

    private func share(_ payload: ReaderSharePayload) async {
        let current = model.onlineBook ?? OnlineBookReference(shelfBook: book)
        let result = await ReaderShareCoordinator(
            book: current, original: original, files: files
        ).prepare(payload)
        switch result {
        case .file(let file):
            shareItem = ReaderShareSheetItem(file: file)
        case .clipboard:
            model.toast.show(message: "分享副本创建失败，内容已复制到剪贴板", key: "share-clipboard",
                             feedbackEnabled: model.frontmost, sceneActive: model.sceneActive)
        }
    }

    private func drainInBackground() {
        let handle = UIApplication.shared.beginBackgroundTask(withName: "Save reading position")
        Task {
            defer { if handle != .invalid { UIApplication.shared.endBackgroundTask(handle) } }
            await sampleSurface()
            await model.drain()
        }
    }
}

private extension ReaderPaper {
    var systemStatusBarScheme: ColorScheme {
        let value = statusForegroundARGB
        let luma = ((value >> 16) & 0xFF) * 299 + ((value >> 8) & 0xFF) * 587 + (value & 0xFF) * 114
        return luma > 128_000 ? .dark : .light
    }
}
