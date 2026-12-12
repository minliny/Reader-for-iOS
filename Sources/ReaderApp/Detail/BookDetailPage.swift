import ReaderDesign
import SwiftUI

struct BookDetailPageUiState: Sendable, Equatable {
    let book: ReaderBookUiState
    let chapters: [ReaderChapterUiState]
}

enum BookDetailPageIntent: Sendable, Equatable {
    case read
    case readChapter(Int64)
    case directory
    case shelfAction
}

struct BookDetailPage: View {
    let state: BookDetailPageUiState
    let send: (BookDetailPageIntent) -> Void
    @Environment(\.readerTheme) private var theme
    @State private var introExpanded = false

    var body: some View {
        ReaderPageScaffold("") {
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                    detailInfoCard
                    summaryCard
                    directoryPreview
                    Color.clear.frame(height: 96)
                }
                .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
                .padding(.top, CGFloat(ReaderDesignMetrics.spaceMedium))
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            detailFooter
        }
        .foregroundStyle(theme.primaryText)
        .accessibilityIdentifier("book-detail-content")
    }

    private var book: ReaderBookUiState { state.book }

    private var detailInfoCard: some View {
        ReaderCard {
            HStack(alignment: .top, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                BookCover(entry: book).frame(width: 108, height: 148)
                VStack(alignment: .leading, spacing: 7) {
                    Text(book.title)
                        .readerTypography(ReaderDesignMetrics.appTitle, relativeTo: .title)
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(3)
                        .accessibilityIdentifier("detail-book-title")
                    if !book.author.isEmpty {
                        Text(book.author)
                            .readerTypography(ReaderDesignMetrics.rowLabel, relativeTo: .body)
                            .foregroundStyle(theme.secondaryText)
                    }
                    if !book.isLocal, let latest = book.lastChapter, !latest.isEmpty {
                        Text("最新：\(latest)")
                            .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    Text(book.isLocal ? "本地文件" : book.displaySource)
                        .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .caption)
                        .foregroundStyle(theme.accent)
                    if let group = book.group, !group.isEmpty {
                        Text(group)
                            .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .caption)
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(theme.accentTint, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var summaryCard: some View {
        ReaderCard {
            VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceExtraSmall)) {
                Text("内容简介")
                    .readerTypography(ReaderDesignMetrics.pageTitle, relativeTo: .headline)
                Text(book.intro?.isEmpty == false ? book.intro! : "暂无简介")
                    .readerTypography(ReaderDesignMetrics.rowLabel, relativeTo: .body)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(introExpanded ? nil : 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let intro = book.intro,
                   !intro.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   intro.count > 120 {
                    Button(introExpanded ? "收起" : "展开") {
                        introExpanded.toggle()
                    }
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.accent)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                        alignment: .trailing
                    )
                    .buttonStyle(.plain)
                }
            }
        }
        .accessibilityIdentifier("detail-summary-card")
    }

    private var directoryPreview: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("目录预览")
                    .readerTypography(ReaderDesignMetrics.pageTitle, relativeTo: .headline)
                Text("\(state.chapters.count) 章")
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.secondaryText)
                    .monospacedDigit()
                Spacer()
                ReaderButton("完整目录", systemImage: "list.bullet", kind: .quiet) {
                    send(.directory)
                }
                .accessibilityIdentifier("detail-directory")
            }
            .padding(CGFloat(ReaderDesignMetrics.cardPadding))
            ForEach(Array(state.chapters.prefix(4))) { chapter in
                Button {
                    send(.readChapter(chapter.index))
                } label: {
                    HStack(spacing: 8) {
                        Text(chapter.resolvedTitle)
                            .readerTypography(ReaderDesignMetrics.rowLabel)
                            .foregroundStyle(
                                chapter.index == book.currentChapterIndex
                                    ? theme.accent
                                    : theme.primaryText
                            )
                            .lineLimit(1)
                        if chapter.index == book.currentChapterIndex {
                            Text("在读")
                                .readerTypography(ReaderDesignMetrics.rowDetail)
                                .foregroundStyle(theme.onAccent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.accentFill, in: Capsule())
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    .padding(.horizontal, CGFloat(ReaderDesignMetrics.cardPadding))
                    .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(theme.divider)
                            .frame(height: 1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("detail-preview-chapter-\(chapter.index)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            theme.surface,
            in: .rect(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
                .stroke(theme.outline, lineWidth: 1)
        )
        .clipShape(.rect(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius)))
        .accessibilityIdentifier("detail-directory-preview")
    }

    private var detailFooter: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [theme.background.opacity(0), theme.background],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 26)
            ReaderFloatingBottomBar {
                HStack(spacing: 8) {
                    ReaderButton(book.hasReadingPosition ? "继续阅读" : "开始阅读", fillsWidth: true) {
                        send(.read)
                    }
                    .accessibilityIdentifier("detail-read")
                    ReaderButton("已在书架", kind: .quiet) {
                        send(.shelfAction)
                    }
                    .accessibilityIdentifier("detail-shelf-state")
                }
            }
            .padding(.bottom, 8)
            .background(theme.background)
        }
        .accessibilityIdentifier("detail-footer-dock")
    }
}
