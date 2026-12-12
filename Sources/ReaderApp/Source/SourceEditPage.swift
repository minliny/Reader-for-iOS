import ReaderDesign
import SwiftUI

struct SourceEditPageUiState: Sendable, Equatable {
    let name: String
    let rules: String
    let baseURL: String
    let saving: Bool
    let issue: String?
    let canSave: Bool
}

enum SourceEditPageIntent: Sendable, Equatable {
    case changeName(String)
    case changeRules(String)
    case cancel
    case save
}

struct SourceEditPage: View {
    let state: SourceEditPageUiState
    let send: (SourceEditPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            Form {
                Section("基本资料") {
                    TextField(
                        "书源名称",
                        text: Binding(
                            get: { state.name },
                            set: { send(.changeName($0)) }
                        )
                    )
                    .readerTypography(ReaderDesignMetrics.sourceRowTitle)
                    .accessibilityIdentifier("source.edit.name")
                    Text(state.baseURL)
                        .readerTypography(ReaderDesignMetrics.sourceStatusText)
                        .foregroundStyle(theme.secondaryText)
                }
                Section("书源规则") {
                    TextEditor(
                        text: Binding(
                            get: { state.rules },
                            set: { send(.changeRules($0)) }
                        )
                    )
                    .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
                    .frame(minHeight: CGFloat(ReaderDesignMetrics.sourceImportPasteHeight))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("书源规则 JSON")
                    .accessibilityIdentifier("source.edit.rules")
                }
                if let issue = state.issue {
                    Section {
                        Text(issue)
                            .readerTypography(ReaderDesignMetrics.rowDetail)
                            .foregroundStyle(theme.danger)
                            .accessibilityIdentifier("source.edit.conflict")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
        }
        .navigationTitle("编辑书源")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { send(.cancel) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(state.saving ? "保存中" : "保存") { send(.save) }
                    .disabled(!state.canSave)
                    .accessibilityIdentifier("source.edit.save")
            }
        }
    }
}
