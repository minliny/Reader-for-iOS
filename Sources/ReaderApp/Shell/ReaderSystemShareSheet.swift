import ReaderCoreBridge
import ReaderHost
import SwiftUI
import UIKit

enum ReaderSharePayload: Sendable {
    case selection(String)
    case bookNews
    case original
}

enum ReaderSharePresentation: Equatable {
    case file(URL)
    case clipboard(String)
}

struct ReaderShareSheetItem: Identifiable {
    let id = UUID()
    let file: URL
}

@MainActor
struct ReaderShareCoordinator {
    private let bookTitle: String
    private let bookAuthor: String
    private let bookKind: String?
    private let bookLastChapter: String?
    let original: LocalBookOriginalData?
    let files: FileAndAssetHost
    let pasteboard: @MainActor (String) -> Void

    init(
        book: BookshelfEntryData,
        original: LocalBookOriginalData?,
        files: FileAndAssetHost,
        pasteboard: @escaping @MainActor (String) -> Void = { UIPasteboard.general.string = $0 }
    ) {
        bookTitle = book.title
        bookAuthor = book.author
        bookKind = book.kind
        bookLastChapter = book.lastChapter
        self.original = original
        self.files = files
        self.pasteboard = pasteboard
    }

    init(
        book: OnlineBookReference,
        original: LocalBookOriginalData?,
        files: FileAndAssetHost,
        pasteboard: @escaping @MainActor (String) -> Void = { UIPasteboard.general.string = $0 }
    ) {
        bookTitle = book.title
        bookAuthor = book.author ?? ""
        bookKind = book.kind
        bookLastChapter = book.lastChapter
        self.original = original
        self.files = files
        self.pasteboard = pasteboard
    }

    func prepare(_ payload: ReaderSharePayload) async -> ReaderSharePresentation {
        switch payload {
        case .selection(let text):
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return fallback("未选择可分享的文字") }
            return await textCopy(value, kind: .selection)
        case .bookNews:
            return await textCopy(bookNewsText, kind: .bookNews)
        case .original:
            guard let original else { return fallback(bookNewsText) }
            do {
                let retained = try await files.retained(sha256: original.sha256)
                guard retained.sha256 == original.sha256 else {
                    throw ReaderShareFailure.invalidSource
                }
                let copy = try await files.shares.makeOriginalCopy(
                    from: retained.path, sourceFormat: original.sourceFormat
                )
                return .file(copy)
            } catch {
                return fallback(bookNewsText)
            }
        }
    }

    var bookNewsText: String {
        var lines = ["《\(bookTitle)》"]
        if !bookAuthor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("作者：\(bookAuthor)")
        }
        if let kind = bookKind, !kind.isEmpty {
            lines.append("类型：\(kind)")
        }
        if let latest = bookLastChapter, !latest.isEmpty {
            lines.append("最新：\(latest)")
        }
        lines.append("来自 Reader")
        return lines.joined(separator: "\n")
    }

    private func textCopy(_ text: String, kind: ReaderShareKind) async -> ReaderSharePresentation {
        do {
            return .file(try await files.shares.makeTextCopy(text, kind: kind))
        } catch {
            return fallback(text)
        }
    }

    private func fallback(_ text: String) -> ReaderSharePresentation {
        pasteboard(text)
        return .clipboard(text)
    }
}

public struct ReaderSystemShareSheet: UIViewControllerRepresentable {
    public let file: URL
    public let completion: ((UIActivity.ActivityType?, Bool) -> Void)?

    public init(file: URL, completion: ((UIActivity.ActivityType?, Bool) -> Void)? = nil) {
        self.file = file
        self.completion = completion
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        controller.completionWithItemsHandler = { type, completed, _, _ in
            completion?(type, completed)
        }
        return controller
    }

    public func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
