import ReaderDesign
import SwiftUI

struct SettingsPageUiState: Sendable, Equatable {
    var keepAwake: Bool
    var shelfSort: ShelfSort
    var appearance: ReaderAppearance
    var paper: String
    var speechAvailable: Bool
    var backupAvailable: Bool
}

enum SettingsPageIntent: Sendable, Equatable {
    case setKeepAwake(Bool)
    case setShelfSort(ShelfSort)
    case setAppearance(ReaderAppearance)
    case setPaper(String)
    case openSpeech
    case openBackup
}

struct SettingsPage: View {
    let state: SettingsPageUiState
    let send: (SettingsPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            Form {
                Section {
                    ReaderToggleRow(
                        "阅读时保持屏幕常亮",
                        isOn: Binding(
                            get: { state.keepAwake },
                            set: { send(.setKeepAwake($0)) }
                        )
                    )
                } header: {
                    Label {
                        Text("通用")
                    } icon: {
                        ReaderIcon(ReaderIconRegistry.settingsNavigation)
                            .frame(width: 18, height: 18)
                    }
                }
                Section("书架") {
                    ReaderSegmentedControl(
                        options: ShelfSort.allCases,
                        selection: Binding(
                            get: { state.shelfSort },
                            set: { send(.setShelfSort($0)) }
                        ),
                        title: \.label
                    )
                    .accessibilityLabel("排序")
                }
                Section("外观") {
                    ReaderSegmentedControl(
                        options: ReaderAppearance.allCases,
                        selection: Binding(
                            get: { state.appearance },
                            set: { send(.setAppearance($0)) }
                        ),
                        title: \.label
                    )
                    .accessibilityLabel("应用外观")
                    VStack(spacing: 0) {
                        ForEach(ReaderPaper.all, id: \.id) { paper in
                            ReaderChoiceRow(
                                paper.name,
                                selected: state.paper == paper.id
                            ) {
                                send(.setPaper(paper.id))
                            }
                        }
                    }
                    .accessibilityLabel("默认阅读纸底")
                }
                if state.speechAvailable {
                    Section("朗读") {
                        navigationRow(
                            "朗读引擎与音色",
                            icon: ReaderIconRegistry.ttsHeadphones,
                            identifier: "reader-settings-tts"
                        ) {
                            send(.openSpeech)
                        }
                    }
                }
                if state.backupAvailable {
                    Section("本地备份") {
                        navigationRow(
                            "导出与恢复书库",
                            icon: ReaderIconRegistry.storage,
                            identifier: "reader-settings-backup"
                        ) {
                            send(.openBackup)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
        }
    }

    private func navigationRow(
        _ title: String,
        icon: ReaderIconMapping,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    Text(title)
                } icon: {
                    ReaderIcon(icon, squareSize: 18)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(theme.secondaryText)
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
