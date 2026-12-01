import ReaderDesign
import SwiftUI

struct SourceGroupNameEditorPageUiState: Sendable, Equatable {
    let isNew: Bool
    let name: String
    let saving: Bool
    let error: String?
    let canSave: Bool
}

enum SourceGroupNameEditorPageIntent: Sendable, Equatable {
    case changeName(String)
    case cancel
    case save
}

struct SourceGroupNameEditorPage: View {
    let state: SourceGroupNameEditorPageUiState
    let send: (SourceGroupNameEditorPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            Form {
                Section("分组名称") {
                    TextField(
                        "名称",
                        text: Binding(
                            get: { state.name },
                            set: { send(.changeName($0)) }
                        )
                    )
                    .readerTypography(ReaderDesignMetrics.rowLabel)
                    .accessibilityIdentifier("source.group.name")
                }
                if let error = state.error {
                    Text(error)
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                        .foregroundStyle(theme.danger)
                        .accessibilityIdentifier("source.group.error")
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
        }
        .disabled(state.saving)
        .navigationTitle(state.isNew ? "新建分组" : "重命名分组")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { send(.cancel) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(state.saving ? "保存中" : "保存") { send(.save) }
                    .disabled(!state.canSave)
                    .accessibilityIdentifier("source.group.save")
            }
        }
    }
}
