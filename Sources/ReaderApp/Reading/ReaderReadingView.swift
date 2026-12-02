import SwiftUI

enum ReaderReadingSheet: String, Identifiable { case info, sourceSwitch, downloads; var id: String { rawValue } }

enum ReaderControlModule { case home, directory, appearance, search, notes, rules, settings, records, autoPage }

struct ReaderReadingHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct ReaderReadingView: View {
    @ObservedObject var model: ReaderApplicationModel
    @ObservedObject var preferences: ReaderPreferences
    let session: ReaderActiveSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject var motion = ReaderControlMotionDriver()
    @StateObject var brightness = ReaderBrightnessOwner()
    @StateObject var textTools = ReaderTextToolsState()
    @StateObject var bookmarks = ReaderBookmarkState()
    @StateObject var rules: ReaderRuleWorkspace
    @StateObject var fontLibrary = ReaderFontLibrary()
    @StateObject private var imageOwner = ReaderChapterImageOwner()
    @StateObject var display = ReaderDisplaySessionOwner()
    @StateObject var automaticPage = ReaderAutoPageOwner()
    @StateObject private var confirmation = ReaderNativeAlertOwner()
    @State var module: ReaderControlModule = .home
    @State var moreVisible = false
    @State var pendingSheet: ReaderReadingSheet?
    @State var sheet: ReaderReadingSheet?
    @State private var fontFallbackReported: String?
    @State private var localKind: ReaderLocalPresentationKind?
    @State private var ebookDocument: ReaderEbookDocument?
    @State private var ebookArchive: ReaderEbookArchiveReader?
    @State private var surfaceFailure: String?
    @State private var surfaceLoading = false
    @State var surfaceReady = false
    @State private var surfaceGeneration = UUID()
    @State var scrubFraction: Double?
    @State private var recoveryBusy = false
    @State var pointerHeld = false
    @State var directoryQuery = ""
    @State var directoryDescending = false
    @State var directoryBookmarks = false
    @State var directorySnapshot: ReaderDirectorySnapshot?
    @State var directoryFailure: String?
    @State var directoryCollapsed = Set<String>()
    @State var directoryLoading = false
    @State var directoryGeneration = UUID()
    @State var directoryAnchor: String?
    @State var directoryLocatePending = false
    @State var directoryLoadedGeneration = UUID()
    @State var moduleParents: [ReaderControlModule] = []
    @State var readingHeaderHeight: CGFloat = 54
    #if DEBUG
    @StateObject var dockHitDiagnostics = ReaderDockHitDiagnostics()
    #endif
    @ScaledMetric(relativeTo: .body) private var footerHeight: CGFloat = 24

    init(model: ReaderApplicationModel, preferences: ReaderPreferences, session: ReaderActiveSession) {
        self.model = model; self.preferences = preferences; self.session = session
        _rules = StateObject(wrappedValue: ReaderRuleWorkspace(identity: session.book.id))
    }

    private var paper: ReaderPaperPalette { ReaderPaperPalette(theme: preferences.theme) }
    var palette: ReaderPalette { ReaderPalette(preferences.appDark ? .dark : .light) }
    var controlsVisible: Bool { motion.isPresented }
    var fullProgress: CGFloat { motion.expansion }
    var controlContentLayout: ReaderControlContentLayout {
        ReaderMetrics.controlContent(category: ReaderMetrics.controlContentCategory(for: dynamicTypeSize))
    }
    var effectiveReduceMotion: Bool { reduceMotion || preferences.reduceMotion }
    var canRefreshOnlineChapter: Bool {
        session.book.sourceId != "local" && model.libraryService is any ReaderOnlineContentRefreshing
    }
    private var onlineChapterNeedsRefresh: Bool {
        canRefreshOnlineChapter && (session.content.contentRefreshRequired == true || session.content.sourceCorrectionRequired == true)
    }
    private var surfaceIdentity: String {
        "\(session.book.id)|\(session.content.chapterIndex)|\(session.content.bodyVersion ?? "")|\(session.content.processingVersion ?? "")"
    }
    var originalFormat: Bool { localKind?.kind == .ebook }
    var automaticPageAvailable: Bool {
        guard model.selection == nil else { return false }
        return session.book.sourceId != "local" || localKind != nil && localKind?.reimportRequired == false
            || !(model.libraryService is any ReaderLibraryFeatures)
    }
    var fraction: Double {
        session.content.scalarCount == 0 ? 0 : Double(session.scalarOffset) / Double(session.content.scalarCount)
    }

    var body: some View {
        GeometryReader { geometry in
            let controlLayout = controlViewport(size: geometry.size, safe: geometry.safeAreaInsets)
            // Reserve the footer in the viewport as well as at the end of the
            // chapter. An end-of-content inset alone lets intermediate lines
            // paint behind the footer. Keep the viewport stable while controls move.
            let footerSpace = footerHeight + 1 + max(0, 23 - geometry.safeAreaInsets.bottom)
            ZStack(alignment: .bottom) {
                ReaderPaperBackground(theme: preferences.theme).ignoresSafeArea()
                ReaderBrightnessAttachment(owner: brightness).frame(width: 0, height: 0)
                ReaderDisplayAttachment(owner: display).frame(width: 0, height: 0)
                let windowWidth = geometry.size.width + geometry.safeAreaInsets.leading + geometry.safeAreaInsets.trailing
                let margin = ReaderMetrics.readingHorizontalInset(width: windowWidth,
                    safeHorizontal: max(geometry.safeAreaInsets.leading, geometry.safeAreaInsets.trailing))
                    readerSurface(geometry: geometry, margin: margin, footerSpace: footerSpace)
                        .clipped()
                        .padding(.bottom, footerSpace)
                        .allowsHitTesting(!model.sourceSwitchFrozen)
                        .accessibilityHidden(controlsVisible || model.sourceSwitchFrozen)
                    if !controlsVisible {
                        VStack {
                            Spacer()
                        HStack {
                            Text(session.book.title).lineLimit(1)
                            Spacer(minLength: 12)
                            Text("\(Int(fraction * 100))%").accessibilityIdentifier("reading-progress")
                        }.font(.custom(ReaderFonts.postScriptName(.ui), size: 12, relativeTo: .body))
                            .foregroundStyle(paper.meta).frame(height: footerHeight)
                            .padding(.leading, max(0, 25 - geometry.safeAreaInsets.leading))
                            .padding(.trailing, max(0, 25 - geometry.safeAreaInsets.trailing))
                            .padding(.bottom, max(0, 23 - geometry.safeAreaInsets.bottom))
                        }.allowsHitTesting(false)
                    }
                if controlsVisible {
                    Color.black.opacity(0.07 * motion.visibility).ignoresSafeArea().contentShape(Rectangle())
                        .onTapGesture { dismissControls() }
                        .allowsHitTesting(!model.sourceSwitchFrozen)
                    controlDock(layout: controlLayout)
                        .environment(\.colorScheme, preferences.appDark ? .dark : .light)
                        .offset(x: controlLayout.dockOffsetX)
                        .padding(.bottom, controlLayout.dockBottomPadding)
                        .allowsHitTesting(!model.sourceSwitchFrozen)
                        .accessibilityHidden(model.sourceSwitchFrozen)
                }
                if let message = model.recoveryMessage {
                    VStack {
                        ReaderRecoveryNotice(message: message, busy: recoveryBusy) {
                            recoveryBusy = true
                            Task { _ = await model.flushReading(); recoveryBusy = false }
                        }.environment(\.colorScheme, preferences.appDark ? .dark : .light)
                            .padding(.horizontal, 16).padding(.top, 8)
                        Spacer()
                    }
                } else if model.onlineChapterRefreshPending {
                    VStack {
                        ReaderRecoveryNotice(message: "正在核对本章正文与阅读位置", busy: model.onlineChapterRefreshBusy,
                                             title: "正文待核对", actionTitle: "核对正文") {
                            automaticPage.pause()
                            Task { await model.reconcileOnlineChapterRefresh() }
                        }.environment(\.colorScheme, preferences.appDark ? .dark : .light)
                            .padding(.horizontal, 16).padding(.top, 8)
                            .accessibilityIdentifier("reader-content-refresh-pending")
                        Spacer()
                    }
                } else if onlineChapterNeedsRefresh && !controlsVisible {
                    VStack {
                        ReaderRecoveryNotice(message: "本章正文需要更新，当前正文与阅读位置已保留", busy: model.onlineChapterRefreshBusy,
                                             title: "正文需要更新", actionTitle: "更新本章", retry: requestOnlineChapterRefresh)
                            .environment(\.colorScheme, preferences.appDark ? .dark : .light)
                            .disabled(model.sourceSwitchFrozen || model.chapterLoading || model.closingReader)
                            .padding(.horizontal, 16).padding(.top, 8)
                            .accessibilityIdentifier("reader-content-refresh-required")
                        Spacer()
                    }
                } else if controlsVisible {
                    VStack {
                        readingHeader.frame(width: controlLayout.topBarWidth)
                            .disabled(model.sourceSwitchFrozen)
                            .offset(x: controlLayout.topBarOffsetX,
                                    y: -8 * (1 - motion.visibility))
                            .opacity(motion.visibility)
                            .allowsHitTesting(motion.visibility > 0 && !model.sourceSwitchFrozen)
                            .padding(.top, controlLayout.topBarPadding)
                        Spacer()
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if model.chapterLoading || model.closingReader {
                    ProgressView().tint(palette.green).padding(18).background(palette.card, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                }
            }.onAppear {
                configureMotion(size: geometry.size, safe: geometry.safeAreaInsets); brightness.enterReader(); reportFontFallback()
                display.onError = { model.showFeedback($0) }
                display.update(screenTimeout: preferences.screenTimeout, orientation: preferences.orientation); display.enterReader()
            }
                .onChange(of: geometry.size) { _, size in configureMotion(size: size, safe: geometry.safeAreaInsets) }
                .onChange(of: geometry.safeAreaInsets) { _, safe in configureMotion(size: geometry.size, safe: safe) }
                .onChange(of: module) { _, _ in configureMotion(size: geometry.size, safe: geometry.safeAreaInsets) }
                .onChange(of: dynamicTypeSize) { _, _ in configureMotion(size: geometry.size, safe: geometry.safeAreaInsets) }
                .onPreferenceChange(ReaderReadingHeaderHeightKey.self) { height in
                    // A hidden/unmounted header contributes the empty preference.
                    // Retain its last real measurement for the next presentation.
                    guard height.isFinite, height > 0, height != readingHeaderHeight else { return }
                    readingHeaderHeight = max(54, height)
                    configureMotion(size: geometry.size, safe: geometry.safeAreaInsets)
                }
        }
        .preferredColorScheme(preferences.theme.isDark ? .dark : .light)
        .statusBarHidden(preferences.hideStatusBar && !controlsVisible)
        .persistentSystemOverlays(preferences.hideNavigationBar ? .hidden : .automatic)
        .task(id: surfaceIdentity) { await loadSurface() }
        .task(id: surfaceIdentity) {
            if session.book.sourceId != "local" {
                await imageOwner.load(book: session.book, content: session.content,
                    service: model.libraryService as? ReaderLibraryService)
            } else { imageOwner.cancel() }
        }
        .onChange(of: imageOwner.assets.revision) { _, _ in
            if !imageOwner.assets.settled(for: session.content) { surfaceReady = false }
        }
        .onChange(of: surfaceIdentity) { _, _ in surfaceReady = false }
        .readerConfirmation(confirmation)
        .onChange(of: model.foreground) { _, active in
            if !active { automaticPage.pause(); moreVisible = false; pendingSheet = nil; pointerHeld = false; motion.cancelDrag(reduceMotion: effectiveReduceMotion); scrubFraction = nil }
        }
        .onChange(of: preferences.screenTimeout) { _, value in display.update(screenTimeout: value, orientation: preferences.orientation) }
        .onChange(of: preferences.orientation) { _, value in display.update(screenTimeout: preferences.screenTimeout, orientation: value) }
        .onChange(of: preferences.longPressSelectText) { _, enabled in
            if !enabled { model.updateSelection(start: 0, end: 0, text: "", sessionID: session.id, restorationID: session.restorationID) }
        }
        .onDisappear { textTools.cancelSearch(); imageOwner.cancel(); model.setReadingBodyVisible(false, sessionID: session.id); automaticPage.stop(); pendingSheet = nil; moreVisible = false; pointerHeld = false; motion.stop(publishingFinalSample: false); brightness.leaveReader(); display.leaveReader() }
        .onChange(of: reduceMotion) { _, enabled in
            if enabled { motion.move(to: motion.target, reduceMotion: true) }
        }
        .onChange(of: preferences.reduceMotion) { _, enabled in
            if enabled { motion.move(to: motion.target, reduceMotion: true) }
        }
        .onChange(of: preferences.autoPageSeconds) { _, value in automaticPage.setSpeed(value) }
        .onChange(of: model.selection) { _, value in if value != nil { automaticPage.pause() } }
        .onChange(of: model.sourceSwitchFrozen) { _, frozen in
            if frozen {
                automaticPage.pause(); moreVisible = false; pendingSheet = nil; pointerHeld = false
                motion.cancelDrag(reduceMotion: effectiveReduceMotion); scrubFraction = nil
            }
            updateReadingTimeVisibility()
        }
        .onChange(of: controlsVisible) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: model.foreground) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: model.chapterLoading) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: model.closingReader) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: surfaceReady) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: surfaceLoading) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: surfaceFailure) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: sheet) { _, _ in updateReadingTimeVisibility() }
        .onChange(of: model.importResultVisible) { _, presented in
            if presented { automaticPage.pause() }
            updateReadingTimeVisibility()
        }
        .sheet(item: $sheet) { route in
            Group {
                switch route {
                case .info: ReaderReadingBookInfo(model: model, book: session.book)
                case .sourceSwitch: ReaderOnlineSwitchPanel(model: model, preferences: preferences, session: session)
                case .downloads: ReaderOnlineDownloadPanel(model: model, session: session)
                }
            }.preferredColorScheme(preferences.appDark ? .dark : .light)
        }
        .onChange(of: preferences.fontPostScriptName) { _, _ in reportFontFallback() }
        .onChange(of: pointerHeld) { _, held in
            if !held { motion.cancelDrag(reduceMotion: effectiveReduceMotion) }
        }
    }

    /// Shared scalar/selection boundary; original-format electronic books join
    /// here without replacing the reader's navigation or position owner.
    @ViewBuilder
    private func readerSurface(geometry: GeometryProxy, margin: CGFloat, footerSpace: CGFloat) -> some View {
        let width = geometry.size.width + geometry.safeAreaInsets.leading + geometry.safeAreaInsets.trailing
        let horizontal = preferences.horizontalMargin == 0 ? margin : max(preferences.horizontalMargin,
            max(geometry.safeAreaInsets.leading, geometry.safeAreaInsets.trailing))
        Group {
        if let failure = surfaceFailure {
            ReaderPageState(title: "正文暂不可展示", detail: failure, actionTitle: "重试") { Task { await loadSurface() } }
        } else if let kind = localKind, kind.reimportRequired {
            ReaderPageState(title: "需要重新处理原书", detail: "保留书架与阅读数据，由 Core 重新建立原格式定位。", actionTitle: "重新处理") { confirmReprocess() }
        } else if originalFormat {
            if let document = ebookDocument, let archive = ebookArchive {
                ReaderEbookSurface(document: document, content: session.content, archiveReader: archive,
                    scalarOffset: session.scalarOffset, restorationID: session.restorationID,
                    fontSize: preferences.fontSize, lineHeight: preferences.lineHeight, horizontalInset: horizontal,
                    safeLeft: geometry.safeAreaInsets.leading, safeRight: geometry.safeAreaInsets.trailing,
                    bottomInset: max(0, ReaderMetrics.readingBottomInset(width: width) - geometry.safeAreaInsets.bottom - footerSpace), paper: paper,
                    positionChanged: { model.recordVisibleOffset($0, sessionID: session.id, restorationID: session.restorationID) },
                    selectionChanged: { start, end, text in
                        model.updateSelection(start: start, end: end, text: text, sessionID: session.id, restorationID: session.restorationID)
                    }, centerTapped: { if controlsVisible { dismissControls() } else { invokeControls() } },
                    failed: { error in
                        guard model.reader?.id == session.id,
                              model.reader?.content.chapterIndex == session.content.chapterIndex,
                              model.reader?.content.bodyVersion == session.content.bodyVersion,
                              model.reader?.content.processingVersion == session.content.processingVersion else { return }
                        automaticPage.pause(); surfaceFailure = error.localizedDescription
                    }, bookmarkSelectionAction: { Task { _ = await model.addBookmark() } },
                    noteSelectionAction: { select(.notes); motion.move(to: .full, reduceMotion: effectiveReduceMotion) },
                    fontName: fontLibrary.resolvedFont(named: preferences.fontPostScriptName, size: preferences.fontSize)?.fontName,
                    paragraphSpacing: preferences.paragraphSpacing, letterSpacing: preferences.letterSpacing,
                    firstLineIndentEm: preferences.firstLineIndentEm,
                    alignment: preferences.textAlignment == .justified ? .justified : .left,
                    paged: preferences.pageMode == .paged, highlights: model.highlights,
                    pageTurnID: automaticPage.turnID, automaticPageEnabled: automaticPage.nativePagingEnabled,
                    pageCommitted: handleAutomaticPage,
                    layoutReady: nativeLayoutReady,
                    manualInteraction: { display.interaction(); automaticPage.pause() }, reducePageMotion: effectiveReduceMotion,
                    automaticHighlightProgress: preferences.autoPageFollowHighlight && automaticPage.nativePagingEnabled ? automaticPage.progress : nil,
                    transition: preferences.pageTransition,
                    pageBoundary: { direction in
                        automaticPage.pause()
                        Task { await model.moveChapter(direction, landingAtEnd: direction < 0) }
                    }, longPressSelectText: preferences.longPressSelectText,
                    readerFont: fontLibrary.resolvedFont(named: preferences.fontPostScriptName, size: preferences.fontSize))
            } else { ReaderPageState(title: "正在读取原格式正文", loading: true) }
        } else if session.book.sourceId == "local", model.libraryService is any ReaderLibraryFeatures, localKind == nil {
            ReaderPageState(title: "正在核对正文格式", loading: true)
        } else {
        ReaderTextBodySurface(surface: ReaderTextSurface(content: session.content, scalarOffset: session.scalarOffset,
            restorationID: session.restorationID, fontSize: preferences.fontSize,
            lineHeight: preferences.lineHeight, horizontalInset: horizontal,
            safeLeft: geometry.safeAreaInsets.leading, safeRight: geometry.safeAreaInsets.trailing,
            bottomInset: max(0, ReaderMetrics.readingBottomInset(width: width) - geometry.safeAreaInsets.bottom - footerSpace), paper: paper,
            positionChanged: { model.recordVisibleOffset($0, sessionID: session.id, restorationID: session.restorationID) },
            centerTapped: { if controlsVisible { dismissControls() } else { invokeControls() } },
            selectionChanged: { start, end, text in
                model.updateSelection(start: start, end: end, text: text, sessionID: session.id, restorationID: session.restorationID)
            }, bookmarkSelectionAction: {
                Task {
                    guard model.reader?.id == session.id, model.reader?.restorationID == session.restorationID else { return }
                    _ = await model.addBookmark()
                }
            }, noteSelectionAction: {
                guard model.reader?.id == session.id, model.reader?.restorationID == session.restorationID else { return }
                select(.notes); motion.move(to: .full, reduceMotion: effectiveReduceMotion)
            }, fontName: fontLibrary.resolvedFont(named: preferences.fontPostScriptName, size: preferences.fontSize)?.fontName, paragraphSpacing: preferences.paragraphSpacing,
            letterSpacing: preferences.letterSpacing, firstLineIndentEm: preferences.firstLineIndentEm,
            alignment: preferences.textAlignment == .justified ? .justified : .left,
            paged: preferences.pageMode == .paged, highlights: model.highlights,
            pageTurnID: automaticPage.turnID, automaticPageEnabled: automaticPage.nativePagingEnabled,
            pageCommitted: handleAutomaticPage,
            layoutReady: nativeLayoutReady,
            manualInteraction: { display.interaction(); automaticPage.pause() }, reducePageMotion: effectiveReduceMotion,
            automaticHighlightProgress: preferences.autoPageFollowHighlight && automaticPage.nativePagingEnabled ? automaticPage.progress : nil,
            longPressSelectText: preferences.longPressSelectText,
            readerFont: fontLibrary.resolvedFont(named: preferences.fontPostScriptName, size: preferences.fontSize),
            imageAssets: imageOwner.assets),
            mode: preferences.pageMode, transition: preferences.pageTransition,
            pageBoundary: { direction in
                automaticPage.pause()
                Task { await model.moveChapter(direction, landingAtEnd: direction < 0) }
            }, alignPageBottom: preferences.alignPageBottom)
        }
        }.overlay(alignment: .topLeading) {
            if surfaceFailure != nil || localKind?.reimportRequired == true || surfaceLoading || !surfaceReady {
                Button("阅读控制") { invokeControls() }.font(ReaderTypography.font(.action))
                    .padding(12).background(palette.card, in: Capsule()).padding(12)
            }
        }
    }

    private func nativeLayoutReady() {
        guard model.reader?.id == session.id, model.reader?.restorationID == session.restorationID else { return }
        surfaceReady = true
        automaticPage.layoutReady(chapterIndex: session.content.chapterIndex)
    }

    private func updateReadingTimeVisibility() {
        model.setReadingBodyVisible(surfaceReady && !controlsVisible && sheet == nil && !model.importResultVisible &&
            !surfaceLoading && surfaceFailure == nil && localKind?.reimportRequired != true,
            sessionID: session.id)
    }

    private func loadSurface() async {
        guard session.book.sourceId == "local", let feature = model.libraryService as? any ReaderLibraryFeatures else { return }
        let generation = UUID(); surfaceGeneration = generation
        let identity = surfaceIdentity
        surfaceReady = false; surfaceLoading = true; surfaceFailure = nil
        localKind = nil; ebookDocument = nil; ebookArchive = nil
        defer { if generation == surfaceGeneration { surfaceLoading = false } }
        do {
            let kind = try await feature.localPresentationKind(for: session.book)
            guard !Task.isCancelled, generation == surfaceGeneration, identity == surfaceIdentity else { return }
            guard kind.sourceId == session.book.sourceId, kind.bookId == session.book.bookId else { throw ReaderLibraryError.invalidPosition }
            if kind.kind == .ebook, !kind.reimportRequired {
                let document = try await feature.ebookPresentation(for: session.book, chapterIndex: session.content.chapterIndex)
                try document.validate(content: session.content)
                let source = try await feature.retainedSourceURL(for: session.book)
                guard !Task.isCancelled, generation == surfaceGeneration, identity == surfaceIdentity else { return }
                ebookDocument = document
                ebookArchive = ReaderEbookArchiveReader(sourceURL: source, bookID: session.book.bookId)
            }
            localKind = kind
        } catch {
            guard !Task.isCancelled, generation == surfaceGeneration else { return }
            surfaceFailure = error.localizedDescription
        }
    }

    func confirmReprocess() {
        automaticPage.pause()
        let expected = session.id
        confirmation.confirm("重新处理本书？", message: "使用已保存的正文和 TXT 目录规则，由 Core 迁移阅读位置、书签与笔记；原文件保留。", actionTitle: "重新处理") {
            guard model.reader?.id == expected else { return }
            Task {
                _ = await model.actions.perform("重新处理本书", scope: session.book.id) { id in
                    try await model.reprocessLocalCurrentBook(operationID: id)
                }
            }
        }
    }

    private func reportFontFallback() {
        guard let name = preferences.fontPostScriptName else { fontFallbackReported = nil; return }
        guard fontLibrary.resolvedFont(named: name, size: preferences.fontSize) == nil, fontFallbackReported != name else { return }
        fontFallbackReported = name
        model.showFeedback("所选字体缺失或来源无法核实，正文暂用内置字体；原选择已保留")
    }

    func startAutomaticPage() {
        guard automaticPageAvailable, model.foreground, !model.chapterLoading, !model.closingReader, !model.sourceSwitchFrozen else { return }
        dismissControls()
        automaticPage.start(seconds: preferences.autoPageSeconds,
            duration: Double(preferences.autoPageTimerMinutes * 60 + preferences.autoPageTimerSeconds))
    }

    private func handleAutomaticPage(_ id: UUID, _ outcome: ReaderNativePageOutcome) {
        guard model.reader?.id == session.id, automaticPage.turnID == id else { return }
        switch outcome {
        case .advanced: automaticPage.committed(id)
        case .cancelled: automaticPage.pause()
        case .chapterEnd:
            guard let position = session.chapters.firstIndex(where: { $0.index == session.content.chapterIndex }),
                  session.chapters.indices.contains(position + 1) else { automaticPage.stop(); return }
            let next = session.chapters[position + 1].index
            let originalSession = session
            let owner = automaticPage
            owner.waitingForChapter(next, turn: id)
            Task {
                await model.changeChapterAutomatically(to: next, fromChapter: originalSession.content.chapterIndex,
                    sessionID: originalSession.id, restorationID: originalSession.restorationID, turnID: id, owner: owner)
            }
        }
    }
}
