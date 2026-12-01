import ReaderDesign
import SwiftUI

struct DirectoryPageUiState: Sendable, Equatable {
    let chapters: [ReaderChapterUiState]
    let selected: Int64?
}

enum DirectoryPageIntent: Sendable, Equatable {
    case select(Int64)
    case close
}

struct DirectoryPage: View {
    let state: DirectoryPageUiState
    let send: (DirectoryPageIntent) -> Void
    @State private var search = ""
    @State private var ascending = true
    @Environment(\.readerTheme) private var theme

    var body: some View {
        NavigationStack {
            ReaderPageScaffold("") {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(filtered) { chapter in
                            Button {
                                send(.select(chapter.index))
                            } label: {
                                row(chapter)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("directory-chapter-\(chapter.index)")
                            Rectangle()
                                .fill(theme.divider)
                                .frame(height: 1)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, CGFloat(ReaderDesignMetrics.screenInset))
                }
                .background(theme.background)
                .accessibilityIdentifier("book-directory")
            }
            .navigationTitle("目录 · \(state.chapters.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { send(.close) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        ascending.toggle()
                    } label: {
                        Image(systemName: ascending ? "arrow.down" : "arrow.up")
                            .frame(
                                minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                            )
                    }
                    .accessibilityLabel(ascending ? "正序" : "倒序")
                }
            }
            .searchable(text: $search, prompt: "搜索章节")
        }
    }

    private var filtered: [ReaderChapterUiState] {
        state.chapters.filter {
            search.isEmpty || $0.resolvedTitle.localizedCaseInsensitiveContains(search)
        }
    }

    private func row(_ chapter: ReaderChapterUiState) -> some View {
        HStack(spacing: 12) {
            Text((chapter.index + 1).formatted())
                .monospacedDigit()
                .readerTypography(ReaderDesignMetrics.rowDetail, relativeTo: .caption)
                .foregroundStyle(theme.mutedText)
                .frame(minWidth: 24, alignment: .trailing)
            Text(chapter.resolvedTitle)
                .readerTypography(ReaderDesignMetrics.rowLabel, relativeTo: .body)
                .foregroundStyle(
                    state.selected == chapter.index ? theme.accent : theme.primaryText
                )
                .lineLimit(2)
            Spacer()
            if state.selected == chapter.index {
                Image(systemName: "book.fill")
                    .foregroundStyle(theme.accent)
            }
        }
        .padding(.leading, CGFloat(max(0, min(4, chapter.level ?? 0))) * 10)
        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
        .contentShape(Rectangle())
    }
}
