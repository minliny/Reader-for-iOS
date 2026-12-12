import ReaderDesign

struct ReaderUiState: Sendable, Equatable {
    let page: ReaderPageState?
    let overlay: ReaderOverlayState
    let isBusy: Bool

    init(page: ReaderPageState? = nil, overlay: ReaderOverlayState = .hidden,
         isBusy: Bool = false) {
        self.page = page
        self.overlay = overlay
        self.isBusy = isBusy
    }

    var retryIntent: ReaderUiIntent? {
        guard case .failed(_, let generation) = page, let generation else { return nil }
        return .retry(actionGeneration: generation)
    }
}

enum ReaderUiIntent: Sendable, Equatable {
    case retry(actionGeneration: Int)
    case dismissOverlay
}

enum ReaderBookContentKind: String, Sendable, Equatable {
    case text, manga, audio
}

struct ReaderBookUiState: Identifiable, Sendable, Equatable {
    struct Identity: Hashable, Sendable {
        let sourceId: String
        let bookId: String
    }

    let sourceId: String
    let bookId: String
    let title: String
    let author: String
    let coverURL: String?
    let intro: String?
    let kind: String?
    let lastChapter: String?
    let sourceName: String?
    let group: String?
    let currentChapterTitle: String?
    let currentChapterIndex: Int64?
    let chapterCount: Int64?
    let readProgress: Int64?
    let contentKind: ReaderBookContentKind?
    let hasReadingPosition: Bool

    var id: Identity { .init(sourceId: sourceId, bookId: bookId) }
    var isLocal: Bool { sourceId == "local" }
    var isManga: Bool { contentKind == .manga }

    var displaySource: String {
        if let sourceName, !sourceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return ReaderBookUiState.cleanDisplaySourceName(sourceName)
        }
        return sourceId
    }

    private static func cleanDisplaySourceName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        var index = trimmed.unicodeScalars.startIndex
        var strippedDecorative = false
        while index < trimmed.unicodeScalars.endIndex {
            let scalar = trimmed.unicodeScalars[index].value
            let decorative = (0x1F000...0x1FAFF).contains(scalar) ||
                (0x2600...0x27BF).contains(scalar) ||
                (0x2300...0x23FF).contains(scalar) ||
                (0x25A0...0x25FF).contains(scalar) ||
                (0x2B00...0x2BFF).contains(scalar) ||
                (0xFE00...0xFE0F).contains(scalar) ||
                scalar == 0x200D ||
                scalar == 0x20E3 ||
                (0xE0020...0xE007F).contains(scalar)
            if decorative {
                strippedDecorative = true
                index = trimmed.unicodeScalars.index(after: index)
                continue
            }
            let separator = scalar <= 0x20 || scalar == 0x3000 || scalar == 0x00B7 ||
                scalar == 0x2022 || scalar == 0x007C
            if strippedDecorative && separator {
                index = trimmed.unicodeScalars.index(after: index)
                continue
            }
            break
        }
        let cleaned = String(trimmed.unicodeScalars[index...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? trimmed : cleaned
    }
}

struct ReaderChapterUiState: Identifiable, Sendable, Equatable, Hashable {
    let index: Int64
    let title: String
    let displayTitle: String?
    let level: Int64?

    var id: Int64 { index }
    var resolvedTitle: String { displayTitle ?? title }
}

struct ReaderRecoveryUiState: Sendable, Equatable {
    let title: String
    let message: String
    let generation: Int
    let action: ReaderRecoveryAction?
}

struct ReaderTaskProgressUiState: Sendable, Equatable {
    let title: String
    let completed: Int
    let failed: Int
    let total: Int
}
