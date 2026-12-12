import ReaderCoreBridge
import ReaderDesign
import ReaderHost
import SwiftUI

struct SettingsScreen: View {
    let runtime: CoreRuntimeActor?
    let backups: M4BackupService?
    @AppStorage("reader.appearance") private var appearance = ReaderAppearance.system
    @AppStorage("reader.shelf.sort") private var shelfSort = ShelfSort.added
    @AppStorage("reader.keepAwake") private var keepAwake = false
    @AppStorage("reader.paper") private var paper = ReaderPaper.all[0].id
    @State private var route: Route?

    private enum Route: Hashable {
        case speech
        case backup
    }

    var body: some View {
        SettingsPage(state: uiState, send: handle)
            .navigationTitle("设置")
            .navigationDestination(item: $route) { route in
                switch route {
                case .speech:
                    if let runtime {
                        SpeechConfigurationScreen(
                            configuration: SpeechConfiguration(runtime: runtime)
                        )
                    }
                case .backup:
                    if let backups {
                        M4BackupSettingsScreen(service: backups)
                    }
                }
            }
    }

    private var uiState: SettingsPageUiState {
        SettingsPageUiState(
            keepAwake: keepAwake,
            shelfSort: shelfSort,
            appearance: appearance,
            paper: paper,
            speechAvailable: runtime != nil,
            backupAvailable: backups != nil
        )
    }

    private func handle(_ intent: SettingsPageIntent) {
        switch intent {
        case .setKeepAwake(let value):
            keepAwake = value
        case .setShelfSort(let value):
            shelfSort = value
        case .setAppearance(let value):
            appearance = value
        case .setPaper(let value):
            paper = value
        case .openSpeech:
            if runtime != nil { route = .speech }
        case .openBackup:
            if backups != nil { route = .backup }
        }
    }
}
