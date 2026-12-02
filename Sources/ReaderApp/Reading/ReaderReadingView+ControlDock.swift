import SwiftUI
#if DEBUG
import OSLog
#endif

extension ReaderReadingView {
    var readingHeader: some View {
        HStack(spacing: 8) {
            ReaderIconAction(icon: .back, label: "返回书架") { automaticPage.stop(); Task { await model.closeReader() } }
                .disabled(model.sourceSwitchFrozen).accessibilityIdentifier("leave-reader")
            VStack(alignment: .leading, spacing: 5) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(session.book.title)
                        .font(.custom(ReaderFonts.postScriptName(.serifBold), size: 16, relativeTo: .body))
                        .foregroundStyle(palette.readInk).lineLimit(1)
                        .accessibilityIdentifier("reading-book:" + session.book.id)
                }.accessibilityElement(children: .contain)
                    .accessibilityIdentifier("reading-header-book-title")
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(session.content.chapterTitle) · \(session.book.sourceName ?? (session.book.sourceId == "local" ? "本地" : "在线"))")
                        .font(.custom(ReaderFonts.postScriptName(.serif), size: 12, relativeTo: .body))
                        .foregroundStyle(palette.app("TOK_READ_MUTED")).lineLimit(1)
                        .accessibilityIdentifier("reading-chapter:\(session.content.chapterIndex)")
                }.accessibilityElement(children: .contain)
                    .accessibilityIdentifier("reading-header-chapter-title")
            }.fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 45)
            ReaderIconAction(icon: .more, label: "更多阅读操作") { automaticPage.pause(); moreVisible = true }
                .popover(isPresented: $moreVisible, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                    moreMenu.onDisappear(perform: dispatchMoreAction).presentationCompactAdaptation(.popover)
                }.accessibilityIdentifier("reader-more")
            ReaderIconAction(icon: .chevronDown, label: "收起阅读控制") { dismissControls() }
        }.padding(.horizontal, 13).padding(.vertical, 4.5).frame(minHeight: 54)
            .background(palette.app("TOK_READ_SURFACE"), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1))
            .background {
                GeometryReader { geometry in
                    Color.clear.preference(key: ReaderReadingHeaderHeightKey.self, value: geometry.size.height)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("reading-header-surface")
            .environment(\.colorScheme, preferences.appDark ? .dark : .light)
    }

    func controlDock(layout: ReaderControlViewportLayout) -> some View {
        let width = layout.dockWidth
        let height = motion.dockHeight
        let p = fullProgress
        let inset = min(13, width / 4)
        let fullWidth = max(0, width - inset * 2)
        let quickWidth = max(0, fullWidth - 52)
        let contentLayout = controlContentLayout
        let integrated = contentLayout.needsIntegratedScroll(quickHeight: motion.quickHeight)
        let quickContentHeight = contentLayout.quickViewportHeight(dockHeight: motion.quickHeight)
        let contentWidth = quickWidth + (fullWidth - quickWidth) * p
        let contentHeight = quickContentHeight + (contentLayout.fullViewportHeight(dockHeight: motion.fullHeight) - quickContentHeight) * p
        let endpointInput = !pointerHeld && !motion.isDragging && (p == 0 || p == 1) && motion.visibility > 0
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24).fill(palette.app("TOK_READ_SURFACE"))
                .frame(width: width, height: height)
            RoundedRectangle(cornerRadius: 24).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1)
                .frame(width: width, height: height).allowsHitTesting(false)
            if integrated {
                integratedControlContent(layout: contentLayout, width: fullWidth, endpointInput: endpointInput)
                    .frame(width: fullWidth, height: contentLayout.integratedViewportHeight(dockHeight: height, hasHeader: module != .home))
                    .offset(x: inset, y: contentLayout.integratedTop(hasHeader: module != .home))
                    .allowsHitTesting(endpointInput).accessibilityHidden(!endpointInput)
            } else {
                if module != .home {
                    RoundedRectangle(cornerRadius: 12).fill(palette.panel)
                        .frame(width: fullWidth, height: contentLayout.fullViewportHeight(dockHeight: motion.fullHeight))
                        .offset(x: inset, y: contentLayout.fullTop).opacity(p).allowsHitTesting(false)
                    RoundedRectangle(cornerRadius: 8).fill(palette.panel)
                        .frame(width: contentWidth, height: contentHeight)
                        .offset(x: inset, y: contentLayout.contentTop(progress: p)).opacity(1 - p).allowsHitTesting(false)
                }
                dockModuleContent(layout: contentLayout, quickContentHeight: quickContentHeight, integrated: false)
                    .frame(width: contentWidth, height: max(0, contentHeight), alignment: .topLeading)
                    .clipped().offset(x: inset, y: contentLayout.contentTop(progress: p))
                    .allowsHitTesting(endpointInput).accessibilityHidden(!endpointInput)
                if module != .home {
                    controlModuleHeader(layout: contentLayout)
                        .frame(width: fullWidth, height: contentLayout.headerHeight)
                        .offset(x: inset, y: contentLayout.headerTop)
                        .opacity(p).allowsHitTesting(endpointInput && p > 0)
                }
                ReaderBrightnessRail(owner: brightness)
                    .offset(x: width - 13.56 - 38 + (38 + 13.56) * p, y: contentLayout.quickTop)
                    .opacity(1 - p).allowsHitTesting(endpointInput && p < 1)
                    .accessibilityHidden(!endpointInput || p >= 1)
                moduleNavigation(layout: contentLayout, width: max(0, width - 24))
                    .offset(x: 12, y: height - contentLayout.navigationHeight - contentLayout.bottomGap + contentLayout.navigationExpansionOffset * p)
                    .opacity(1 - p).allowsHitTesting(endpointInput && p < 1)
                    .accessibilityHidden(!endpointInput || p >= 1)
            }
            Capsule().fill(palette.app("TOK_READ_HANDLE")).frame(width: 42, height: 4)
                .offset(x: (width - 42) / 2, y: 9).allowsHitTesting(false)
            ReaderControlTouchCap(
                label: module == .home ? "控制栏拖动区域，向下关闭" : p == 1 ? "完整控制栏，轻点收起" : "快捷控制栏，轻点展开",
                began: { time in display.interaction(); pointerHeld = true; motion.dragChanged(translationY: 0, time: time) },
                changed: { translation, time in motion.dragChanged(translationY: translation, time: time) },
                ended: { translation, time in
                    motion.dragEnded(translationY: translation, time: time, reduceMotion: effectiveReduceMotion)
                    pointerHeld = false
                },
                cancelled: { pointerHeld = false; motion.cancelDrag(reduceMotion: effectiveReduceMotion) },
                activated: {
                    if module == .home { dismissControls() }
                    else if fullProgress == 1 { collapse() } else { expand() }
                })
                .frame(width: width, height: min(19, height))
                .accessibilityIdentifier("control-grabber")
        }.frame(width: width, height: height, alignment: .topLeading).clipped()
            .opacity(layout.fullHeight > 0 ? motion.visibility : 0).offset(y: motion.offsetY)
            .allowsHitTesting(layout.fullHeight > 0).accessibilityHidden(layout.fullHeight <= 0)
            .foregroundStyle(palette.ink)
            .shadow(color: .black.opacity(preferences.appDark ? 0.2 : 0.08), radius: 20, y: 8)
            .accessibilityElement(children: .contain)
            #if DEBUG
            .environment(\.readerDockHitDiagnostics, dockHitDiagnostics)
            .background {
                ReaderDockHitDiagnosticsAttachment(owner: dockHitDiagnostics,
                    input: .init(module: String(describing: module), progress: p, endpointInput: endpointInput))
                    .frame(width: 0, height: 0)
            }
            .onChange(of: dockInputTraceKey(progress: p, endpointInput: endpointInput), initial: true) { _, _ in
                traceDockInput(progress: p, endpointInput: endpointInput)
            }
            #endif
    }

    @ViewBuilder
    private func dockModuleContent(layout: ReaderControlContentLayout, quickContentHeight: CGFloat, integrated: Bool) -> some View {
        Group {
            if module == .home {
                if !integrated && quickContentHeight < layout.quickNaturalHeight {
                    ScrollView { quickContent(layout) }.scrollIndicators(.hidden)
                } else { quickContent(layout) }
            } else if module == .directory { directoryContent }
            else if module == .appearance {
                ScrollView {
                    ReaderReadingPreferencesPanel(preferences: preferences, fontLibrary: fontLibrary,
                        supportsBottomAlignment: !originalFormat && preferences.pageMode == .paged).padding(12)
                }.scrollIndicators(.hidden)
            }
            else if module == .search { ReaderContentSearchPanel(model: model, state: textTools, book: session.book) }
            else if module == .notes { ReaderAnnotationsPanel(model: model, state: textTools, book: session.book, presentationActive: controlsVisible) }
            else if module == .rules { ReaderRuleToolsPanel(model: model, state: rules, book: session.book, presentationActive: controlsVisible) }
            else if module == .records { ReaderReadingRecordPanel(model: model) }
            else if module == .autoPage {
                ReaderAutoPagePanel(owner: automaticPage, preferences: preferences, progress: fullProgress, available: automaticPageAvailable,
                    previousEnabled: session.chapters.first?.index != session.content.chapterIndex && !model.chapterLoading,
                    nextEnabled: session.chapters.last?.index != session.content.chapterIndex && !model.chapterLoading,
                    previous: { automaticPage.pause(); Task { await model.moveChapter(-1) } },
                    next: { automaticPage.pause(); Task { await model.moveChapter(1) } },
                    start: startAutomaticPage)
            }
            else { readingSettings }
        }
    }

    private func integratedControlContent(layout: ReaderControlContentLayout, width: CGFloat, endpointInput: Bool) -> some View {
        let p = fullProgress
        let showsNavigation = p < 1
        let panelHeight = layout.integratedPanelHeight(dockHeight: motion.dockHeight, showsNavigation: showsNavigation)
        return ScrollView {
            VStack(spacing: 0) {
                if module != .home {
                    controlModuleHeader(layout: layout)
                        .frame(minHeight: layout.headerHeight)
                        .padding(.bottom, layout.headerGap)
                }
                HStack(alignment: .top, spacing: 14) {
                    dockModuleContent(layout: layout, quickContentHeight: layout.quickNaturalHeight, integrated: true)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .frame(height: module == .home ? nil : panelHeight)
                    if showsNavigation {
                        ReaderBrightnessRail(owner: brightness, height: min(ReaderMetrics.brightnessRail.height, panelHeight))
                            .frame(width: ReaderMetrics.brightnessRail.width)
                            .opacity(1 - p).accessibilityHidden(!endpointInput)
                    }
                }
                if showsNavigation {
                    moduleNavigation(layout: layout, width: width).opacity(1 - p)
                        .padding(.top, layout.navigationGap)
                }
            }.frame(width: width, alignment: .topLeading)
        }.scrollIndicators(.visible).accessibilityIdentifier("control-content-scroll")
    }

    @ViewBuilder private func controlModuleHeader(layout: ReaderControlContentLayout) -> some View {
        if layout.adaptsText {
            VStack(alignment: .leading, spacing: 8) {
                Text(moduleTitle).font(ReaderTypography.font(.controlHeader))
                    .fixedSize(horizontal: false, vertical: true).frame(minHeight: layout.headerLabelHeight)
                HStack {
                    if !moduleParents.isEmpty { ReaderIconAction(icon: .back, label: "返回上一级阅读工具") { backModule() } }
                    Spacer()
                    expandControl(layout: layout)
                }
            }
        } else {
            HStack {
                if !moduleParents.isEmpty { ReaderIconAction(icon: .back, label: "返回上一级阅读工具") { backModule() } }
                Text(moduleTitle).font(ReaderTypography.font(.controlHeader))
                Spacer()
                expandControl(layout: layout)
            }
        }
    }

    private func expandControl(layout: ReaderControlContentLayout) -> some View {
        Button { if fullProgress > 0.5 { collapse() } else { expand() } } label: {
            HStack(spacing: 4) {
                Text(fullProgress > 0.5 ? "收起" : "展开").font(ReaderTypography.font(.controlCollapse))
                ReaderIcon(.chevronDown, size: 16).rotationEffect(.degrees(fullProgress > 0.5 ? 0 : 180))
            }.frame(minWidth: 64, minHeight: layout.adaptsText ? max(44, layout.collapseLabelHeight + 16) : 30)
        }.buttonStyle(ReaderPressFeedback()).accessibilityIdentifier("expand-controls")
    }

    private func moduleNavigation(layout: ReaderControlContentLayout, width: CGFloat) -> some View {
        Group {
            if layout.adaptsText {
                ScrollView(.horizontal) { moduleButtons(layout: layout) }.scrollIndicators(.visible)
            } else { moduleButtons(layout: layout) }
        }.padding(.leading, 9).padding(.top, 9)
            .frame(width: width, height: layout.navigationHeight)
            .background(palette.app("TOK_SURFACE_SOLID_OPAQUE"), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1))
    }

    private func moduleButtons(layout: ReaderControlContentLayout) -> some View {
        HStack(spacing: 4) {
            moduleButton(.home, icon: .bookshelf, label: "阅读", layout: layout)
            moduleButton(.directory, icon: .directory, label: "目录", layout: layout)
            moduleButton(.appearance, icon: .appearance, label: "外观", layout: layout)
            moduleButton(.settings, icon: .settings, label: "设置", layout: layout)
        }
    }

    private var moduleTitle: String {
        switch module { case .home: return "阅读"; case .directory: return "目录"; case .appearance: return "外观"
        case .search: return "正文搜索"; case .notes: return "高亮与笔记"; case .rules: return "规则"
        case .settings: return "阅读设置"; case .records: return "阅读记录"; case .autoPage: return "自动翻页" }
    }

    @ViewBuilder private func quickContent(_ layout: ReaderControlContentLayout) -> some View {
        if layout.adaptsText { accessibleQuickContent(layout) } else {
            VStack(spacing: layout.quickSectionGap) {
                // Host@33f7c7b ReaderControlPanel.ets:1652–1788.
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        chapterStep(-1, icon: .chevronLeft, label: "上一章", layout: layout)
                        Text(session.content.chapterTitle)
                            .font(ReaderTextStyle(.inter, 13, 700, lineHeight: 16.25).font)
                            .foregroundStyle(palette.readInk).lineLimit(1)
                            .frame(maxWidth: .infinity).frame(height: layout.chapterTitleHeight)
                        chapterStep(1, icon: .chevronRight, label: "下一章", layout: layout)
                    }.frame(height: layout.chapterTitleHeight).padding(.horizontal, 11).padding(.top, 10)
                        .frame(height: layout.chapterRowHeight)
                    HStack(spacing: 0) {
                        Text("\(Int(((scrubFraction ?? fraction) * 100).rounded()))%")
                            .frame(width: 26.23, alignment: .leading)
                        ReaderChapterProgressSlider(value: scrubFraction ?? fraction,
                            changed: { scrubFraction = $0 },
                            committed: { model.seek(to: $0); scrubFraction = nil },
                            cancelled: { scrubFraction = nil })
                            .frame(maxWidth: .infinity).frame(height: layout.progressLabelHeight)
                            .accessibilityLabel("章节阅读进度").accessibilityIdentifier("chapter-progress")
                        Text("共 \(session.chapters.count) 章")
                            .minimumScaleFactor(0.8).allowsTightening(true)
                            .frame(width: 39, height: layout.progressLabelHeight, alignment: .trailing).padding(.leading, 5.5)
                    }
                    .font(ReaderTextStyle(.inter, 9, 400, lineHeight: 9).font)
                    .foregroundStyle(palette.app("TOK_READ_MUTED")).lineLimit(1)
                    .frame(height: layout.progressLabelHeight).padding(.horizontal, 11).padding(.top, 6).frame(height: layout.progressLabelHeight)
                }.frame(height: layout.summaryHeight, alignment: .top)
                    .background(palette.panel, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1))
                HStack(spacing: 8) {
                    quickAction("搜索", icon: .search, layout: layout) { select(.search) }
                    quickAction("自动翻页", icon: .autoPage, layout: layout) { select(.autoPage) }
                    quickAction("替换", icon: .replace, layout: layout) { select(.rules) }
                }.padding(.leading, 9).frame(height: layout.actionPanelHeight)
                    .background(palette.panel, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1))
            }
        }
    }

    private func accessibleQuickContent(_ layout: ReaderControlContentLayout) -> some View {
        VStack(spacing: layout.quickSectionGap) {
            accessibleQuickSummary(layout)
            accessibleQuickActions(layout)
        }
    }

    // Keep structural metadata small on the device main stack. Erasing only
    // the call site still instantiates the whole original opaque view type.
    // These fixed boundaries keep all bindings and actions in this owner.
    private func accessibleQuickSummary(_ layout: ReaderControlContentLayout) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: 8) {
            AnyView(Text(session.content.chapterTitle).font(ReaderTextStyle(.inter, 13, 700, lineHeight: 16.25).font)
                .fixedSize(horizontal: false, vertical: true).frame(minHeight: layout.chapterTitleHeight))
            AnyView(HStack {
                chapterStep(-1, icon: .chevronLeft, label: "上一章", layout: layout)
                Spacer()
                chapterStep(1, icon: .chevronRight, label: "下一章", layout: layout)
            })
            AnyView(VStack(alignment: .leading, spacing: 6) {
                Text("\(Int(((scrubFraction ?? fraction) * 100).rounded()))%")
                Text("共 \(session.chapters.count) 章")
            }.font(ReaderTextStyle(.inter, 9, 400, lineHeight: 9).font)
                .fixedSize(horizontal: false, vertical: true).frame(minHeight: layout.progressLabelHeight)
                .foregroundStyle(palette.app("TOK_READ_MUTED")))
            AnyView(ReaderChapterProgressSlider(value: scrubFraction ?? fraction,
                changed: { scrubFraction = $0 }, committed: { model.seek(to: $0); scrubFraction = nil },
                cancelled: { scrubFraction = nil }).frame(height: 44)
                .accessibilityLabel("章节阅读进度").accessibilityIdentifier("chapter-progress"))
        }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1)))
    }

    private func accessibleQuickActions(_ layout: ReaderControlContentLayout) -> AnyView {
        AnyView(VStack(spacing: 8) {
            AnyView(quickAction("搜索", icon: .search, layout: layout) { select(.search) })
            AnyView(quickAction("自动翻页", icon: .autoPage, layout: layout) { select(.autoPage) })
            AnyView(quickAction("替换", icon: .replace, layout: layout) { select(.rules) })
        }.padding(9).frame(maxWidth: .infinity)
            .background(palette.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.app("TOK_LINE_STRONG"), lineWidth: 1)))
    }

    private func chapterStep(_ delta: Int, icon: ReaderIconName, label: String, layout: ReaderControlContentLayout) -> some View {
        let enabled = !model.chapterLoading && (delta < 0
            ? session.chapters.first?.index != session.content.chapterIndex
            : session.chapters.last?.index != session.content.chapterIndex)
        return Button { Task { await model.moveChapter(delta) } } label: {
            ReaderIcon(icon, size: 20).frame(width: layout.stepSize, height: layout.stepSize)
                .background(enabled ? palette.readElevated : palette.app("TOK_READ_DISABLED_BG"), in: Circle())
                .opacity(enabled ? 1 : 0.4)
        }.buttonStyle(ReaderPressFeedback()).disabled(!enabled).accessibilityLabel(label)
    }

    private func quickAction(_ title: String, icon: ReaderIconName, layout: ReaderControlContentLayout, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if layout.adaptsText {
                HStack(spacing: 10) {
                    ReaderIcon(icon, size: 24)
                    Text(title).font(ReaderTextStyle(.inter, 11, 800, lineHeight: 13).font)
                        .fixedSize(horizontal: false, vertical: true).frame(minHeight: layout.actionLabelHeight)
                    Spacer(minLength: 0)
                }.padding(.horizontal, 12).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: layout.actionHeight)
                    .background(palette.readElevated, in: RoundedRectangle(cornerRadius: 8))
            } else {
                // Host@33f7c7b ReaderControlPanel.ets:1615–1637.
                VStack(spacing: 0) {
                    ReaderIcon(icon, size: 24).padding(.top, 4.72)
                    Text(title).font(ReaderTextStyle(.inter, 11, 800, lineHeight: 13).font)
                        .foregroundStyle(palette.readInk).lineLimit(1)
                        .frame(maxWidth: .infinity).frame(height: layout.actionLabelHeight).padding(.top, 5.78)
                }.frame(maxWidth: .infinity).frame(height: layout.actionHeight, alignment: .top)
                    .background(palette.readElevated, in: RoundedRectangle(cornerRadius: 8))
            }
        }.buttonStyle(ReaderPressFeedback())
    }

    private var readingSettings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("正文搜索") { openNested(.search) }
                Button("高亮与笔记") { openNested(.notes) }
                Button("替换、字典与目录规则") { openNested(.rules) }
                Button("阅读记录") { openNested(.records) }
                Button("自动翻页") { openNested(.autoPage) }
                Button("字体与排版") { openNested(.appearance) }
                if session.book.sourceId == "local" { Button("按已保存规则重新处理本书") { confirmReprocess() }.disabled(model.actions.hasPending) }
                Button(preferences.theme.isDark ? "切换日间纸色" : "切换夜间纸色") {
                    preferences.theme = preferences.theme.isDark ? .day : .night
                }
            }.font(ReaderTypography.font(.body)).buttonStyle(ReaderPressFeedback())
                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }
    }

    private func moduleButton(_ value: ReaderControlModule, icon: ReaderIconName, label: String, layout: ReaderControlContentLayout) -> some View {
        Button { select(value) } label: {
            // Host@33f7c7b ReaderControlPanel.ets:1978–2007. The active
            // registered SVGs retain the same paths, changing only this ink.
            VStack(spacing: 5) {
                Image(icon.assetName).renderingMode(.template).resizable().scaledToFit()
                    .frame(width: 24, height: 24)
                    .foregroundStyle(module == value ? palette.app("app.control.onPrimary") : palette.readPrimary)
                    .frame(width: 42, height: 42)
                    .background(module == value ? palette.readPrimary : palette.app("TOK_READ_ACTIVE_SOFT"), in: Circle())
                    .accessibilityHidden(true)
                Text(label).font(ReaderTextStyle(.uiBold, 10, 700, lineHeight: 15).font)
                    .foregroundStyle(module == value ? palette.readPrimary : palette.app("TOK_READ_ICON"))
                    .frame(maxWidth: .infinity).frame(height: layout.adaptsText ? nil : layout.moduleLabelHeight)
                    .frame(minHeight: layout.adaptsText ? layout.moduleLabelHeight : nil).lineLimit(1)
                    .fixedSize(horizontal: layout.adaptsText, vertical: layout.adaptsText)
            }.frame(minWidth: layout.adaptsText ? layout.moduleMinimumWidth : nil,
                    maxWidth: layout.adaptsText ? nil : .infinity).frame(height: layout.moduleButtonHeight)
                .contentShape(RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(ReaderPressFeedback()).accessibilityAddTraits(module == value ? .isSelected : [])
            .accessibilityIdentifier("control-module-\(value)")
    }

    private var moreMenu: some View {
        VStack(spacing: 0) {
            Button("书籍信息") { pendingSheet = .info; moreVisible = false }.frame(minHeight: 44)
            if session.book.sourceId != "local" {
                if canRefreshOnlineChapter {
                    Button("重新获取本章", action: requestOnlineChapterRefresh).frame(minHeight: 44)
                        .disabled(model.chapterLoading || model.closingReader || model.sourceSwitchFrozen)
                        .accessibilityIdentifier("reader-refresh-online-chapter")
                }
                Button("切换书源") { pendingSheet = .sourceSwitch; moreVisible = false }.frame(minHeight: 44)
                Button("下载管理") { pendingSheet = .downloads; moreVisible = false }.frame(minHeight: 44)
            }
        }.font(ReaderTypography.font(.body)).padding(12).frame(width: 196)
            .foregroundStyle(palette.ink).background(palette.card).buttonStyle(ReaderPressFeedback())
    }

    func requestOnlineChapterRefresh() {
        let sessionID = session.id
        let restorationID = session.restorationID
        guard canRefreshOnlineChapter, model.foreground, model.reader?.id == sessionID,
              model.reader?.restorationID == restorationID,
              !model.chapterLoading, !model.closingReader, !model.sourceSwitchFrozen else { return }
        automaticPage.pause()
        pendingSheet = nil
        moreVisible = false
        dismissControls()
        Task { await model.refreshOnlineChapter(sessionID: sessionID, restorationID: restorationID) }
    }

    private func dispatchMoreAction() {
        guard let target = pendingSheet, model.reader?.id == session.id, model.foreground else { pendingSheet = nil; return }
        pendingSheet = nil
        dismissControls()
        sheet = target
    }

    func invokeControls() {
        traceGesture("invoke-controls")
        display.interaction()
        automaticPage.pause()
        moduleParents.removeAll()
        module = .home
        #if DEBUG && targetEnvironment(simulator)
        ReaderUIVerificationJournal.record(ReaderUIVerificationJournal.reading, "control-intent",
            tags: ["direction": "open", "module": "home"], flags: ["reduceMotion": effectiveReduceMotion])
        #endif
        motion.move(to: .quick, reduceMotion: effectiveReduceMotion)
    }

    func dismissControls() {
        traceGesture("dismiss-controls")
        scrubFraction = nil
        #if DEBUG && targetEnvironment(simulator)
        ReaderUIVerificationJournal.record(ReaderUIVerificationJournal.reading, "control-intent",
            tags: ["direction": "dismiss"], flags: ["reduceMotion": effectiveReduceMotion])
        #endif
        motion.move(to: .hidden, reduceMotion: effectiveReduceMotion)
    }

    private func traceGesture(_ event: String) {
        #if DEBUG
        Logger(subsystem: "io.reader.minliny", category: "reader-gestures")
            .debug("view event=\(event, privacy: .public) controls=\(controlsVisible) ready=\(surfaceReady)")
        #endif
    }

    #if DEBUG
    private func dockInputTraceKey(progress: CGFloat, endpointInput: Bool) -> String {
        let endpoint = progress == 0 ? "quick" : progress == 1 ? "full" : "transition"
        let visibility = motion.visibility <= 0 ? "hidden" : motion.visibility >= 1 ? "visible" : "transition"
        // Observe category changes, not every display-link sample. The payload
        // captures the actual existing input gate without changing its policy.
        return "\(module)|\(endpoint)|\(visibility)|\(endpointInput)"
    }

    private func traceDockInput(progress: CGFloat, endpointInput: Bool) {
        Logger(subsystem: "io.reader.minliny", category: "reader-gestures")
            .debug("view event=dock-input module=\(String(describing: module), privacy: .public) p=\(Double(progress), privacy: .public) visibility=\(Double(motion.visibility), privacy: .public) pointerHeld=\(pointerHeld) isDragging=\(motion.isDragging) isAnimating=\(motion.isAnimating) endpointInput=\(endpointInput)")
    }
    #endif

    private func expand() {
        motion.move(to: .full, reduceMotion: effectiveReduceMotion)
    }

    private func collapse() {
        motion.move(to: .quick, reduceMotion: effectiveReduceMotion)
    }

    private func openNested(_ value: ReaderControlModule) {
        automaticPage.pause()
        moduleParents.append(module)
        module = value
    }

    private func backModule() {
        guard let parent = moduleParents.popLast() else { return }
        automaticPage.pause(); module = parent
    }

    func select(_ value: ReaderControlModule) {
        display.interaction()
        moduleParents.removeAll()
        automaticPage.pause()
        let previous = module
        module = value
        if value == .home || previous == .home { collapse() }
    }

    func configureMotion(size: CGSize, safe: EdgeInsets) {
        let layout = controlViewport(size: size, safe: safe)
        // The driver needs a positive numeric axis even when no drawable lane
        // remains. Rendering hides the dock for a zero-height budget.
        motion.configure(quickHeight: max(1, layout.quickHeight), fullHeight: max(1, layout.fullHeight),
                         allowsExpansion: module != .home, reduceMotion: effectiveReduceMotion)
    }

    func controlViewport(size: CGSize, safe: EdgeInsets) -> ReaderControlViewportLayout {
        let baseline = ReaderMetrics.controlViewport(size: size, safe: safe)
        let contentLayout = controlContentLayout
        guard readingHeaderHeight > 54 || contentLayout.adaptsText else { return baseline }
        let windowHeight = size.height + safe.top + safe.bottom
        let headerTop = max(19, safe.top + 10)
        let dockTop = max(88, headerTop + max(54, readingHeaderHeight) + 8)
        let fullHeight = min(baseline.fullHeight,
            max(0, windowHeight - dockTop - max(ReaderMetrics.fullBottomGap, safe.bottom)))
        return ReaderControlViewportLayout(topBarWidth: baseline.topBarWidth,
            topBarPadding: baseline.topBarPadding, topBarOffsetX: baseline.topBarOffsetX,
            dockWidth: baseline.dockWidth, dockOffsetX: baseline.dockOffsetX,
            dockBottomPadding: baseline.dockBottomPadding, fullHeight: fullHeight,
            quickHeight: contentLayout.quickDockHeight(baseline: baseline.quickHeight, fullHeight: fullHeight))
    }
}
