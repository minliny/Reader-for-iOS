import SwiftUI

extension ReaderReadingView {
    var directoryContent: AnyView {
        AnyView(VStack(spacing: 6) {
            directoryHeader
            directoryBody
        })
    }

    // Fixed internal type boundaries keep the directory's large conditional
    // view metadata off the containing integrated dock's main-thread stack.
    private var directoryHeader: AnyView {
        AnyView(HStack {
            Button("目录") { directoryBookmarks = false }
                .accessibilityAddTraits(directoryBookmarks ? [] : .isSelected)
            Button("书签") { directoryBookmarks = true }.accessibilityIdentifier("directory-bookmarks")
                .accessibilityAddTraits(directoryBookmarks ? .isSelected : [])
            Spacer()
            Button("章首") { model.seek(toScalar: 0) }
            Button("章尾") { model.seek(toScalar: session.content.scalarCount) }
        }.font(ReaderTypography.font(.caption)).frame(minHeight: 44).padding(.horizontal, 12))
    }

    private var directoryBody: AnyView {
        if directoryBookmarks {
            return AnyView(ReaderBookmarkPanel(model: model, state: bookmarks, book: session.book, presentationActive: controlsVisible))
        }
        return chapterDirectory
    }

    private struct DirectoryReadIdentity: Equatable {
        let sessionID: UUID
        let bookID: String
        let catalogGeneration: UUID
        let query: String
        let descending: Bool
        let collapsedIDs: [String]
    }

    private var directoryReadIdentity: DirectoryReadIdentity {
        .init(sessionID: session.id, bookID: session.book.id, catalogGeneration: session.catalogGeneration,
              query: directoryQuery, descending: directoryDescending, collapsedIDs: directoryCollapsed.sorted())
    }

    private var directoryChapters: [ReaderChapter] {
        let query = directoryQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let values = session.chapters.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
        return directoryDescending ? Array(values.reversed()) : values
    }

    private var canonicalDirectoryEnabled: Bool {
        guard model.libraryService is any ReaderLibraryFeatures else { return true }
        return directorySnapshot?.status == "canonical" && directorySnapshot?.sourceId == session.book.sourceId &&
            directorySnapshot?.bookId == session.book.bookId
    }

    private var chapterDirectory: AnyView {
        AnyView(ScrollViewReader { proxy in
            VStack(spacing: 6) {
                chapterDirectoryControls(proxy: proxy)
                chapterDirectoryBody(proxy: proxy)
            }
        }.task(id: directoryReadIdentity) { await loadDirectory() })
    }

    private func chapterDirectoryControls(proxy: ScrollViewProxy) -> AnyView {
        AnyView(HStack(spacing: 6) {
            TextField("筛选目录标题", text: $directoryQuery).readerField().accessibilityIdentifier("directory-query")
            Button(directoryDescending ? "正序" : "倒序") { directoryDescending.toggle() }
                .frame(minWidth: 44, minHeight: 44)
            Button("定位") {
                directoryLocatePending = true
                directoryQuery = ""; directoryCollapsed.removeAll()
                if canonicalDirectoryEnabled {
                    let expectedSession = session.id
                    let expectedBook = session.book.id
                    Task { @MainActor in
                        await Task.yield()
                        guard canonicalDirectoryEnabled, model.reader?.id == expectedSession,
                              model.reader?.book.id == expectedBook else { return }
                        proxy.scrollTo("canonical-\(session.content.chapterIndex)", anchor: .center)
                        directoryLocatePending = false
                    }
                } else {
                    Task { await loadDirectory() }
                }
            }.frame(minWidth: 44, minHeight: 44).accessibilityIdentifier("locate-current-chapter")
        }.font(ReaderTypography.font(.caption)).padding(.horizontal, 12))
    }

    private func chapterDirectoryBody(proxy: ScrollViewProxy) -> AnyView {
        if model.libraryService is any ReaderLibraryFeatures { return projectedDirectory(proxy: proxy) }
        return canonicalDirectory(proxy: proxy)
    }

    private func canonicalDirectory(proxy: ScrollViewProxy) -> AnyView {
        if directoryChapters.isEmpty { return AnyView(ReaderPageState(title: "没有符合条件的章节")) }
        return AnyView(ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(directoryChapters) { chapter in
                    canonicalChapterRow(chapter)
                }
            }.scrollTargetLayout().padding(.horizontal, 12).padding(.bottom, 12)
        }.scrollPosition(id: $directoryAnchor, anchor: .top).onAppear {
            if directoryAnchor == nil || directoryLocatePending {
                proxy.scrollTo("canonical-\(session.content.chapterIndex)", anchor: .center)
                directoryLocatePending = false
            }
        }.onChange(of: directoryLoadedGeneration) { _, _ in
            if directoryLocatePending, canonicalDirectoryEnabled,
               model.reader?.id == session.id, model.reader?.book.id == session.book.id {
                proxy.scrollTo("canonical-\(session.content.chapterIndex)", anchor: .center)
                directoryLocatePending = false
            }
        })
    }

    private func canonicalChapterRow(_ chapter: ReaderChapter) -> some View {
        let selected = chapter.index == session.content.chapterIndex
        return AnyView(Button { openCanonicalChapter(chapter.index) } label: {
            HStack(spacing: 12) {
                Text(chapter.displayTitle ?? chapter.title).font(ReaderTypography.font(.caption)).multilineTextAlignment(.leading)
                ReaderChapterSourceLabel(isVip: chapter.isVip, isPay: chapter.isPay)
                Spacer(minLength: 0)
                if selected { ReaderIcon(.check, size: 18) }
            }.foregroundStyle(selected ? palette.green : palette.ink)
                .padding(.horizontal, 14).frame(minHeight: 48)
                .background(selected ? palette.primarySoft : .clear, in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(ReaderPressFeedback())
            .disabled(model.chapterLoading || model.closingReader)
            .accessibilityAddTraits(selected ? .isSelected : []))
            .id("canonical-\(chapter.index)").accessibilityIdentifier("chapter-\(chapter.index)")
    }

    private func openCanonicalChapter(_ index: UInt32) {
        let expectedSession = session.id
        let expectedBook = session.book.id
        Task { @MainActor in
            guard canonicalDirectoryEnabled, model.reader?.id == expectedSession,
                  model.reader?.book.id == expectedBook else { return }
            await model.changeChapter(to: index)
        }
    }

    private func projectedDirectory(proxy: ScrollViewProxy) -> AnyView {
        if directoryLoading, directorySnapshot == nil {
            return AnyView(ReaderPageState(title: "正在读取目录", loading: true))
        } else if let directoryFailure, directorySnapshot == nil {
            return AnyView(ReaderPageState(title: directoryFailure, actionTitle: "重试") { Task { await loadDirectory() } })
        } else if let snapshot = directorySnapshot {
            if snapshot.sourceId != session.book.sourceId || snapshot.bookId != session.book.bookId {
                return AnyView(ReaderPageState(title: "目录暂不可用", actionTitle: "重试") { Task { await loadDirectory() } })
            } else if snapshot.status == "canonical" {
                return canonicalDirectory(proxy: proxy)
            } else if snapshot.status != "ready" {
                return AnyView(ReaderPageState(title: "目录暂不可用", detail: snapshot.reason ?? "", actionTitle: "重试") { Task { await loadDirectory() } })
            } else if snapshot.nodes.isEmpty {
                return AnyView(ReaderPageState(title: directoryQuery.isEmpty ? "目录为空" : "没有符合条件的章节"))
            }
            return projectedDirectoryList(snapshot: snapshot, proxy: proxy)
        }
        return AnyView(EmptyView())
    }

    private func projectedDirectoryList(snapshot: ReaderDirectorySnapshot, proxy: ScrollViewProxy) -> AnyView {
        AnyView(ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(snapshot.nodes) { node in
                    projectedDirectoryRow(node, snapshot: snapshot)
                }
            }.scrollTargetLayout().padding(.horizontal, 12).padding(.bottom, 12)
        }.scrollPosition(id: $directoryAnchor, anchor: .top).onAppear {
            if directoryAnchor == nil, let node = snapshot.nodes.first(where: { $0.navigable && $0.chapterIndex == session.content.chapterIndex }) {
                proxy.scrollTo(node.id, anchor: .center)
            }
        }.onChange(of: directoryLoadedGeneration) { _, _ in
            if directoryLocatePending, let node = snapshot.nodes.first(where: { $0.navigable && $0.chapterIndex == session.content.chapterIndex }) {
                proxy.scrollTo(node.id, anchor: .center); directoryLocatePending = false
            }
        })
    }

    private func projectedDirectoryRow(_ node: ReaderDirectoryNode, snapshot: ReaderDirectorySnapshot) -> some View {
        AnyView(Button {
            if node.hasChildren && !node.navigable {
                if directoryCollapsed.contains(node.id) { directoryCollapsed.remove(node.id) }
                else { directoryCollapsed.insert(node.id) }
            } else if node.navigable { Task { await model.jump(node: node, snapshot: snapshot) } }
        } label: {
            HStack(spacing: 8) {
                if node.hasChildren { ReaderIcon(.chevronDown, size: 14).rotationEffect(.degrees(node.expanded ? 0 : -90)) }
                Text(node.displayTitle ?? node.title).font(ReaderTypography.font(.caption)).multilineTextAlignment(.leading)
                ReaderChapterSourceLabel(isVip: node.isVip, isPay: node.isPay)
                Spacer(minLength: 0)
                if node.navigable, node.chapterIndex == session.content.chapterIndex { ReaderIcon(.check, size: 18) }
            }.padding(.leading, 14 + CGFloat(min(node.depth, 6)) * 12).padding(.trailing, 14).frame(minHeight: 48)
                .background(node.navigable && node.chapterIndex == session.content.chapterIndex ? palette.primarySoft : .clear,
                    in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(ReaderPressFeedback())
            .disabled((!node.navigable && !node.hasChildren) || model.chapterLoading || model.closingReader)
            .accessibilityAddTraits(node.navigable && node.chapterIndex == session.content.chapterIndex ? .isSelected : []))
            .accessibilityIdentifier(node.navigable ? "chapter-\(node.chapterIndex ?? 0)" : "directory-node-\(node.id)")
            .id(node.id)
    }

    private func loadDirectory() async {
        guard let feature = model.libraryService as? any ReaderLibraryFeatures else { return }
        let expectedSession = session.id
        let book = session.book
        let generation = UUID(); directoryGeneration = generation; directoryLoading = true
        do {
            let snapshot = try await feature.directory(for: book, query: directoryQuery,
                descending: directoryDescending, collapsedNodeIDs: Array(directoryCollapsed))
            guard directoryGeneration == generation, !Task.isCancelled,
                  model.reader?.id == expectedSession, model.reader?.book.id == book.id else { return }
            guard snapshot.sourceId == book.sourceId, snapshot.bookId == book.bookId else {
                throw ReaderLibraryError.invalidResponse("directory book identity")
            }
            if directorySnapshot?.status != snapshot.status { directoryAnchor = nil }
            directorySnapshot = snapshot; directoryFailure = nil; directoryLoadedGeneration = generation
        } catch {
            guard directoryGeneration == generation, !Task.isCancelled,
                  model.reader?.id == expectedSession, model.reader?.book.id == book.id else { return }
            directoryFailure = error.localizedDescription
            if directorySnapshot != nil { model.showFeedback("目录刷新失败，已有目录保留") }
        }
        if directoryGeneration == generation { directoryLoading = false }
    }
}
