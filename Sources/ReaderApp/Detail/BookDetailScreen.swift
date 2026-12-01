import ReaderCoreBridge
import ReaderDesign
import ReaderHost
import SwiftUI

struct BookDetailScreen: View {
    struct ReadingRoute: Hashable { let chapter: Int64? }

    let identity: BookIdentity
    let runtime: CoreRuntimeActor
    let files: FileAndAssetHost
    let remove: () async -> Bool
    let refreshShelf: () async -> Void
    @State private var model: BookDetailModel = .init()
    @State private var route: ReadingRoute?
    @State private var directory = false
    @State private var editingMetadata = false
    @State private var shareItem: ReaderShareSheetItem?
    @State private var toast = ReaderToastPresenter()
    @State private var confirmation: ReaderConfirmation?
    @State private var removalGeneration = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let book = model.book {
                BookDetailContent(book: book, chapters: model.chapters,
                                  onRead: { route = .init(chapter: nil) }, onDirectory: { directory = true },
                                  onRemove: {
                    removalGeneration += 1
                    confirmation = ReaderConfirmation(title: "移出书架？", message: "《\(book.title)》将从书架移除。",
                                                      confirmTitle: "移除", generation: removalGeneration)
                }, onShelfAction: {
                    removalGeneration += 1
                    confirmation = ReaderConfirmation(title: "移出书架？", message: "《\(book.title)》将从书架移除。",
                                                      confirmTitle: "移除", generation: removalGeneration)
                }, onSelectChapter: { index in route = .init(chapter: index) })
                .navigationDestination(item: $route) { route in
                    ReadingScreen(book: book, chapters: model.chapters, original: model.original,
                                  runtime: runtime, files: files, startChapter: route.chapter) {
                        await load()
                        await refreshShelf()
                    }
                }
                .sheet(isPresented: $directory) {
                    DirectorySheet(chapters: model.chapters, selected: nil) { index in
                        directory = false
                        route = .init(chapter: index)
                    }
                }
                .sheet(isPresented: $editingMetadata) {
                    NavigationStack {
                        BookMetadataEditScreen(book: book, runtime: runtime) { _ in
                            await load()
                            await refreshShelf()
                        }
                    }
                }
                .sheet(item: $shareItem) { item in
                    ReaderSystemShareSheet(file: item.file)
                }
            } else {
                PageState(state: model.state) { expected in
                    guard expected == model.generation else { return }
                    Task { await load() }
                }
            }
        }
        .navigationTitle("书籍详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("刷新") { Task { await load(); await refreshShelf() } }
                    if model.book != nil {
                        Button("编辑书籍信息") { editingMetadata = true }
                    }
                    Button("分享书讯") { Task { await share(.bookNews) } }
                    if model.original != nil {
                        Button("分享原书") { Task { await share(.original) } }
                    }
                    Button("移出书架", role: .destructive) {
                        removalGeneration += 1
                        confirmation = ReaderConfirmation(title: "移出书架？", message: "《\(model.book?.title ?? "此书")》将从书架移除。",
                                                          confirmTitle: "移除", generation: removalGeneration)
                    }
                } label: {
                    ReaderIcon(ReaderIconRegistry.more, squareSize: 20)
                }
                .accessibilityLabel("书籍更多操作")
            }
        }
        .task { await load() }
        .readerConfirmation($confirmation) { generation in
            guard generation == removalGeneration else { return }
            Task {
                if await remove() { dismiss() }
                else { await load() }
            }
        }
        .overlay(alignment: .bottom) {
            if let message = toast.message, phase == .active {
                TransientToast(message: message)
                    .padding(CGFloat(ReaderDesignMetrics.spaceMedium))
            }
        }
        .onDisappear {
            toast.dismiss()
        }
    }

    private func load() async { await model.load(identity, runtime: runtime) }

    private func share(_ payload: ReaderSharePayload) async {
        guard let book = model.book else { return }
        let result = await ReaderShareCoordinator(
            book: book, original: model.original, files: files
        ).prepare(payload)
        switch result {
        case .file(let file):
            shareItem = ReaderShareSheetItem(file: file)
        case .clipboard:
            toast.show(
                message: "分享副本创建失败，内容已复制到剪贴板。",
                key: "book-detail-share", feedbackEnabled: true,
                sceneActive: phase == .active
            )
        }
    }
}

enum BookMetadataEditFailure: Error, Equatable {
    case noChanges
    case titleRequired
    case missingBook
    case versionConflict
}

struct BookMetadataStringDraft {
    let original: String?
    var text: String
    var isCleared: Bool

    init(_ original: String?) {
        self.original = original
        self.text = original ?? ""
        self.isCleared = false
    }

    mutating func clear() {
        text = ""
        isCleared = true
    }

    mutating func keepOriginal() {
        text = original ?? ""
        isCleared = false
    }

    var patch: PatchField<String> {
        if isCleared { return .null }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value == (original ?? "").trimmingCharacters(in: .whitespacesAndNewlines) {
            return .absent
        }
        return value.isEmpty ? .null : .value(value)
    }

    var isUnchanged: Bool {
        if case .absent = patch { return true }
        return false
    }
}

struct BookMetadataEditDraft {
    let baseline: BookshelfEntryData
    var title: String
    var author: BookMetadataStringDraft
    var coverUrl: BookMetadataStringDraft
    var intro: BookMetadataStringDraft
    var kind: BookMetadataStringDraft
    var lastChapter: BookMetadataStringDraft

    init(book: BookshelfEntryData) {
        baseline = book
        title = book.title
        author = .init(book.author)
        coverUrl = .init(book.coverUrl)
        intro = .init(book.intro)
        kind = .init(book.kind)
        lastChapter = .init(book.lastChapter)
    }

    var hasChanges: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines) != baseline.title
            || !Self.isAbsent(author.patch)
            || !Self.isAbsent(coverUrl.patch)
            || !Self.isAbsent(intro.patch)
            || !Self.isAbsent(kind.patch)
            || !Self.isAbsent(lastChapter.patch)
    }

    func params() throws -> BookshelfBookUpdateParams {
        let updatedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if updatedTitle.isEmpty { throw BookMetadataEditFailure.titleRequired }
        let titlePatch = updatedTitle == baseline.title ? nil : updatedTitle
        let params = BookshelfBookUpdateParams(
            sourceId: baseline.sourceId, bookId: baseline.bookId, title: titlePatch,
            author: author.patch, coverUrl: coverUrl.patch, intro: intro.patch,
            kind: kind.patch, lastChapter: lastChapter.patch
        )
        guard titlePatch != nil || !Self.isAbsent(author.patch)
                || !Self.isAbsent(coverUrl.patch) || !Self.isAbsent(intro.patch)
                || !Self.isAbsent(kind.patch) || !Self.isAbsent(lastChapter.patch) else {
            throw BookMetadataEditFailure.noChanges
        }
        return params
    }

    static func metadataMatches(_ lhs: BookshelfEntryData, _ rhs: BookshelfEntryData) -> Bool {
        lhs.sourceId == rhs.sourceId && lhs.bookId == rhs.bookId
            && lhs.title == rhs.title && lhs.author == rhs.author
            && lhs.coverUrl == rhs.coverUrl && lhs.intro == rhs.intro
            && lhs.kind == rhs.kind && lhs.lastChapter == rhs.lastChapter
    }

    private static func isAbsent<T: Codable & Sendable>(_ field: PatchField<T>) -> Bool {
        if case .absent = field { return true }
        return false
    }
}

enum BookMetadataUpdater {
    static func save(
        _ draft: BookMetadataEditDraft, runtime: CoreRuntimeActor
    ) async throws -> BookshelfEntryData {
        let query = BookshelfGetParams(sourceId: draft.baseline.sourceId, bookId: draft.baseline.bookId)
        guard let current = try await runtime.request(ReaderM1.bookshelfGet, query).value.book else {
            throw BookMetadataEditFailure.missingBook
        }
        guard BookMetadataEditDraft.metadataMatches(current, draft.baseline) else {
            throw BookMetadataEditFailure.versionConflict
        }
        let result = try await runtime.request(ReaderM1.bookshelfBookUpdate, draft.params()).value
        guard BookIdentity(result.book) == BookIdentity(draft.baseline) else {
            throw CoreBridgeFailure.endpointMismatch
        }
        return result.book
    }
}

private struct BookMetadataEditScreen: View {
    let book: BookshelfEntryData
    let runtime: CoreRuntimeActor
    let onSaved: (BookshelfEntryData) async -> Void
    @State private var draft: BookMetadataEditDraft
    @State private var saving = false
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.readerTheme) private var theme

    init(
        book: BookshelfEntryData, runtime: CoreRuntimeActor,
        onSaved: @escaping (BookshelfEntryData) async -> Void
    ) {
        self.book = book
        self.runtime = runtime
        self.onSaved = onSaved
        _draft = State(initialValue: BookMetadataEditDraft(book: book))
    }

    var body: some View {
        Form {
            Section("书名") {
                TextField("书名", text: $draft.title)
                    .accessibilityIdentifier("metadata-title")
            }
            draftSection("作者", draft: $draft.author, identifier: "metadata-author")
            draftSection("封面地址", draft: $draft.coverUrl, identifier: "metadata-cover")
            draftSection("简介", draft: $draft.intro, identifier: "metadata-intro", multiline: true)
            draftSection("类型", draft: $draft.kind, identifier: "metadata-kind")
            draftSection("最新章节", draft: $draft.lastChapter, identifier: "metadata-last-chapter")
            if let message {
                Section { Text(message).foregroundStyle(theme.secondaryText) }
            }
        }
        .navigationTitle("编辑书籍信息")
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(saving)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }.disabled(saving)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "保存中" : "保存") { Task { await save() } }
                    .disabled(saving || !draft.hasChanges)
                    .accessibilityIdentifier("metadata-save")
            }
        }
    }

    @ViewBuilder
    private func draftSection(
        _ title: String, draft: Binding<BookMetadataStringDraft>,
        identifier: String, multiline: Bool = false
    ) -> some View {
        Section(title) {
            if draft.wrappedValue.isCleared {
                Label("保存时清除此字段", systemImage: "minus.circle")
                    .foregroundStyle(theme.secondaryText)
            } else if multiline {
                TextField(title, text: draft.text, axis: .vertical)
                    .lineLimit(2...6)
                    .accessibilityIdentifier(identifier)
            } else {
                TextField(title, text: draft.text)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier(identifier)
            }
            HStack {
                Button("保留原值") { draft.wrappedValue.keepOriginal() }
                    .disabled(draft.wrappedValue.isUnchanged)
                Spacer()
                Button("清除", role: .destructive) { draft.wrappedValue.clear() }
                    .disabled(draft.wrappedValue.original == nil || draft.wrappedValue.isCleared)
            }
            .buttonStyle(.plain)
        }
    }

    private func save() async {
        saving = true
        message = nil
        do {
            let updated = try await BookMetadataUpdater.save(draft, runtime: runtime)
            await onSaved(updated)
            dismiss()
        } catch BookMetadataEditFailure.versionConflict {
            message = "书籍信息已在其他窗口更新，请取消后重新编辑。"
        } catch BookMetadataEditFailure.titleRequired {
            message = "书名不能为空。"
        } catch BookMetadataEditFailure.noChanges {
            message = "没有需要保存的修改。"
        } catch {
            message = "保存失败，书籍信息未确认更新。"
        }
        saving = false
    }
}

@MainActor
@Observable
final class BookDetailModel {
    private(set) var book: BookshelfEntryData?
    private(set) var original: LocalBookOriginalData?
    private(set) var chapters: [BookTocEntryData] = []
    private(set) var state = ReaderPageState.loading
    private(set) var generation = 0

    func load(_ identity: BookIdentity, runtime: CoreRuntimeActor) async {
        generation += 1
        let current = generation
        if book == nil { state = .loading }
        do {
            async let metadata = runtime.request(ReaderM1.bookshelfGet, identity.query)
            async let directory = runtime.request(ReaderM1.localBookToc, .init(bookId: identity.bookId))
            let (detail, toc) = try await (metadata.value, directory.value)
            guard current == generation else { return }
            guard let entry = detail.book else { state = .empty("书籍已移出书架"); book = nil; return }
            guard BookIdentity(entry) == identity, toc.bookId == identity.bookId,
                  toc.sourceId == identity.sourceId else { throw CoreBridgeFailure.endpointMismatch }
            book = entry
            original = detail.original
            chapters = toc.toc
        } catch {
            guard current == generation, book == nil else { return }
            state = .failed("暂时无法读取书籍详情。", actionGeneration: current)
        }
    }
}
