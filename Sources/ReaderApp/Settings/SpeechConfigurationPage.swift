import ReaderDesign
import SwiftUI

enum SpeechEngineChoiceUiState: Hashable, Sendable {
    case system(voiceID: String?)
    case http(id: Int64)
}

struct SpeechVoiceUiState: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let language: String
}

struct SpeechHTTPEngineUiState: Identifiable, Hashable, Sendable {
    let id: Int64
    let name: String
}

struct SpeechConfigurationPageUiState: Sendable {
    let selection: SpeechEngineChoiceUiState
    let voices: [SpeechVoiceUiState]
    let engines: [SpeechHTTPEngineUiState]
    var busy = false
    var error: String?
}

enum SpeechConfigurationPageIntent: Sendable {
    case choose(SpeechEngineChoiceUiState)
    case add
    case edit(Int64)
    case reload
}

struct SpeechConfigurationPage: View {
    let state: SpeechConfigurationPageUiState
    let send: (SpeechConfigurationPageIntent) -> Void
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            ScrollView {
                VStack(
                    alignment: .leading,
                    spacing: CGFloat(ReaderDesignMetrics.ttsConfigFormSectionGap)
                ) {
                    if let error = state.error {
                        HStack(alignment: .firstTextBaseline) {
                            Text(error)
                                .foregroundStyle(theme.danger)
                            Spacer()
                            ReaderButton("重试", kind: .quiet) {
                                send(.reload)
                            }
                        }
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                    }
                    systemSection
                    httpSection
                }
                .frame(maxWidth: CGFloat(ReaderDesignMetrics.ttsConfigPanelMaxWidth))
                .padding(CGFloat(ReaderDesignMetrics.ttsConfigFormInlinePadding))
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(theme.background)
            .accessibilityIdentifier("reader-tts-config")
            .overlay(alignment: .topTrailing) {
                if state.busy {
                    ProgressView()
                        .padding(8)
                        .accessibilityLabel("正在读取朗读设置")
                }
            }
        }
    }

    private var systemSection: some View {
        section("系统音色", icon: ReaderIconRegistry.ttsSystemEngine) {
            HStack {
                Text(systemVoiceName)
                    .readerTypography(ReaderDesignMetrics.ttsConfigVoiceSelectedLabel)
                Spacer()
                Menu {
                    Button("系统默认") {
                        send(.choose(.system(voiceID: nil)))
                    }
                    ForEach(state.voices) { voice in
                        Button("\(voice.name)（\(voice.language)）") {
                            send(.choose(.system(voiceID: voice.id)))
                        }
                    }
                } label: {
                    Label("更换", systemImage: "chevron.up.chevron.down")
                        .readerTypography(ReaderDesignMetrics.ttsConfigChoiceSelectedLabel)
                        .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                        .padding(.horizontal, 8)
                }
                .accessibilityIdentifier("reader-tts-voice-picker")
                .disabled(state.busy)
            }
            .padding(12)
            if case .http = state.selection {
                Divider().overlay(theme.divider)
                Button {
                    send(.choose(.system(voiceID: nil)))
                } label: {
                    Text("启用系统音色")
                        .readerTypography(ReaderDesignMetrics.ttsConfigChoiceSelectedLabel)
                        .frame(
                            maxWidth: .infinity,
                            minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                        )
                }
                .accessibilityIdentifier("reader-tts-system-enable")
                .disabled(state.busy)
            }
        }
    }

    private var httpSection: some View {
        section("在线朗读", icon: ReaderIconRegistry.ttsOnlineEngine) {
            if state.engines.isEmpty {
                Text("还没有在线朗读引擎")
                    .readerTypography(
                        ReaderDesignMetrics.ttsConfigVoiceMetadata,
                        relativeTo: .caption
                    )
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            ForEach(state.engines) { engine in
                engineRow(engine)
                Divider().overlay(theme.divider).padding(.horizontal, 12)
            }
            Button {
                send(.add)
            } label: {
                Label("添加在线引擎", systemImage: "plus")
                    .readerTypography(ReaderDesignMetrics.ttsConfigSaveLabel)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
                    )
            }
            .accessibilityIdentifier("reader-tts-engine-add")
            .disabled(state.busy)
        }
    }

    private func engineRow(_ engine: SpeechHTTPEngineUiState) -> some View {
        let active = state.selection == .http(id: engine.id)
        return HStack(spacing: 12) {
            Button {
                send(.edit(engine.id))
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(engine.name)
                        .readerTypography(ReaderDesignMetrics.ttsConfigVoiceLabel)
                        .foregroundStyle(theme.primaryText)
                    Text(active ? "使用中" : "轻点编辑")
                        .readerTypography(ReaderDesignMetrics.ttsConfigVoiceMetadata)
                        .foregroundStyle(active ? theme.accent : theme.secondaryText)
                }
                .frame(
                    maxWidth: .infinity,
                    minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                    alignment: .leading
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reader-tts-engine-edit-\(engine.id)")
            Toggle(
                "启用\(engine.name)",
                isOn: Binding(
                    get: { active },
                    set: { value in
                        send(.choose(value ? .http(id: engine.id) : .system(voiceID: nil)))
                    }
                )
            )
            .labelsHidden()
            .frame(
                minWidth: CGFloat(ReaderDesignMetrics.minimumActionTarget),
                minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget)
            )
            .accessibilityIdentifier("reader-tts-engine-toggle-\(engine.id)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .disabled(state.busy)
    }

    private var systemVoiceName: String {
        guard case .system(let id) = state.selection,
              let voice = state.voices.first(where: { $0.id == id })
        else { return "系统默认" }
        return voice.name
    }

    private func section<Content: View>(
        _ title: String,
        icon: ReaderIconMapping,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ReaderIcon(icon, squareSize: 18)
                Text(title)
                    .readerTypography(
                        ReaderDesignMetrics.ttsConfigManagerTitle,
                        relativeTo: .headline
                    )
                    .accessibilityAddTraits(.isHeader)
            }
            .foregroundStyle(theme.primaryText)
            VStack(spacing: 0, content: content)
                .background(
                    theme.surface,
                    in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
                )
                .overlay {
                    RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
                        .strokeBorder(theme.outline, lineWidth: 0.5)
                }
        }
    }
}
