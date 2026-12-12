import Foundation
import ReaderDesign
import SwiftUI
import UniformTypeIdentifiers

enum SourceImportPageMode: String, CaseIterable, Sendable {
    case text = "文本"
    case file = "文件"
    case url = "网址"
}

enum SourceImportPageGroupStrategy: Sendable, Equatable {
    case preserve
    case fill
    case all
}

struct SourceImportPageGroupUiState: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
}

struct SourceImportPageCandidateUiState: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let groupName: String?
    let exists: Bool
}

struct SourceImportPagePreviewUiState: Sendable, Equatable {
    let rows: [SourceImportPageCandidateUiState]
    let groups: [SourceImportPageGroupUiState]
    let selected: Set<String>
    let strategy: SourceImportPageGroupStrategy
    let targetGroupID: String
    let targetGroupName: String
    let createsTargetGroup: Bool
    let targetReady: Bool
}

enum SourceImportPageBatchStatus: Sendable, Equatable {
    case pending
    case imported
    case failed
}

struct SourceImportPageBatchRowUiState: Identifiable, Sendable, Equatable {
    let id: String
    let name: String
    let status: SourceImportPageBatchStatus
    let error: String?
}

struct SourceImportPageBatchUiState: Sendable, Equatable {
    let running: Bool
    let total: Int
    let completed: Int
    let failed: Int
    let unresolved: Bool
    let rows: [SourceImportPageBatchRowUiState]
}

struct SourceImportPageUiState: Sendable, Equatable {
    let mode: SourceImportPageMode
    let document: String
    let urlText: String
    let fileName: String?
    let busy: Bool
    let canPreview: Bool
    let error: String?
    let preview: SourceImportPagePreviewUiState?
    let submitted: Bool
    let canConfirm: Bool
    let batch: SourceImportPageBatchUiState

    var step: Int {
        submitted ? 3 : (preview == nil ? 1 : 2)
    }
}

enum SourceImportPageIntent: Sendable, Equatable {
    case close
    case setMode(SourceImportPageMode)
    case setDocument(String)
    case setURL(String)
    case selectFile(URL)
    case preview
    case setSelected(id: String, selected: Bool)
    case setStrategy(SourceImportPageGroupStrategy)
    case setTargetGroup(String)
    case setTargetGroupName(String)
    case backToInput
    case confirm
    case done
}

struct SourceImportPage: View {
    let state: SourceImportPageUiState
    let send: (SourceImportPageIntent) -> Void
    @Environment(\.readerTheme) private var theme
    @State private var choosingFile = false
    @State private var confirmation: ReaderConfirmation?
    @State private var confirmationGeneration = 0

    var body: some View {
        ReaderPageScaffold("") {
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceMedium)) {
                    steps
                    if let error = state.error {
                        Text(error)
                            .readerTypography(ReaderDesignMetrics.rowDetail)
                            .foregroundStyle(theme.danger)
                            .accessibilityIdentifier("source.import.error")
                    }
                    if state.submitted {
                        results
                    } else if state.preview != nil {
                        preview
                    } else {
                        input
                    }
                }
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background)
        }
        .navigationTitle("导入书源")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { send(.close) }
            }
        }
        .fileImporter(
            isPresented: $choosingFile,
            allowedContentTypes: [.json, .plainText]
        ) { result in
            if case .success(let url) = result {
                send(.selectFile(url))
            }
        }
        .readerConfirmation($confirmation) { _ in send(.confirm) }
    }

    private var steps: some View {
        HStack {
            ForEach(Array(["输入", "预览", "导入"].enumerated()), id: \.offset) { index, title in
                HStack(spacing: CGFloat(ReaderDesignMetrics.rowBlockSpacing)) {
                    Text("\(index + 1)")
                        .readerTypography(ReaderDesignMetrics.sourceTransferBadgeText)
                        .frame(
                            width: CGFloat(ReaderDesignMetrics.sourceImportStepDiameter),
                            height: CGFloat(ReaderDesignMetrics.sourceImportStepDiameter)
                        )
                        .background(
                            state.step == index + 1 ? theme.accentTint : theme.mutedFill,
                            in: Circle()
                        )
                    Text(title).readerTypography(ReaderDesignMetrics.rowLabel)
                }
                .foregroundStyle(
                    state.step == index + 1 ? theme.accent : theme.secondaryText
                )
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityLabel("第 \(state.step) 步")
    }

    private var input: some View {
        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            Picker(
                "导入方式",
                selection: Binding(
                    get: { state.mode },
                    set: { send(.setMode($0)) }
                )
            ) {
                ForEach(SourceImportPageMode.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("source.import.mode")

            switch state.mode {
            case .text:
                TextEditor(
                    text: Binding(
                        get: { state.document },
                        set: { send(.setDocument($0)) }
                    )
                )
                .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
                .scrollContentBackground(.hidden)
                .frame(minHeight: CGFloat(ReaderDesignMetrics.sourceImportPasteHeight))
                .padding(CGFloat(ReaderDesignMetrics.spaceExtraSmall))
                .background(
                    theme.field,
                    in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
                )
                .accessibilityLabel("书源 JSON")
                .accessibilityIdentifier("source.import.text")
            case .file:
                Button {
                    choosingFile = true
                } label: {
                    Label { Text(state.fileName ?? "选取文件") }
                    icon: { ReaderIcon(ReaderIconRegistry.openDocument) }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("source.import.file")
            case .url:
                TextField(
                    "https://",
                    text: Binding(
                        get: { state.urlText },
                        set: { send(.setURL($0)) }
                    )
                )
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
                .padding(.horizontal, CGFloat(ReaderDesignMetrics.spaceSmall))
                .frame(
                    minHeight: CGFloat(ReaderDesignMetrics.sourceFormFieldMinimumHeight)
                )
                .background(
                    theme.field,
                    in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius))
                )
                .accessibilityIdentifier("source.import.url")
            }
            accentButton(state.busy ? "正在读取" : "预览书源") {
                send(.preview)
            }
            .disabled(!state.canPreview)
            .accessibilityIdentifier("source.import.preview")
        }
    }

    private var preview: some View {
        Group {
            if let preview = state.preview {
                VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
                    Text(
                        "可导入 \(preview.rows.filter { !$0.exists }.count) 条 · "
                            + "将更新 \(preview.rows.filter(\.exists).count) 条"
                    )
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.secondaryText)
                    Picker(
                        "分组策略",
                        selection: Binding(
                            get: { preview.strategy },
                            set: { send(.setStrategy($0)) }
                        )
                    ) {
                        Text("保留").tag(SourceImportPageGroupStrategy.preserve)
                        Text("填充").tag(SourceImportPageGroupStrategy.fill)
                        Text("全部").tag(SourceImportPageGroupStrategy.all)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("source.import.group.strategy")
                    if preview.strategy != .preserve {
                        Picker(
                            "目标分组",
                            selection: Binding(
                                get: { preview.targetGroupID },
                                set: { send(.setTargetGroup($0)) }
                            )
                        ) {
                            ForEach(preview.groups) {
                                Text($0.name).tag($0.id)
                            }
                            Text("新建分组").tag(Self.newGroupTarget)
                        }
                        .accessibilityIdentifier("source.import.group.target")
                        if preview.createsTargetGroup {
                            TextField(
                                "新分组名称",
                                text: Binding(
                                    get: { preview.targetGroupName },
                                    set: { send(.setTargetGroupName($0)) }
                                )
                            )
                            .readerTypography(ReaderDesignMetrics.sourceFilterFieldText)
                            .padding(.horizontal, CGFloat(ReaderDesignMetrics.spaceSmall))
                            .frame(
                                minHeight: CGFloat(
                                    ReaderDesignMetrics.sourceFormFieldMinimumHeight
                                )
                            )
                            .background(
                                theme.field,
                                in: RoundedRectangle(
                                    cornerRadius: CGFloat(ReaderDesignMetrics.inputRadius)
                                )
                            )
                            .accessibilityIdentifier("source.import.group.name")
                        }
                        Text(
                            preview.strategy == .fill
                                ? "填充只处理没有分组的书源；已有分组不会被移动。"
                                : "全部会把所选书源移动到目标分组。"
                        )
                        .readerTypography(ReaderDesignMetrics.rowDetail)
                        .foregroundStyle(theme.secondaryText)
                    }
                    ForEach(preview.rows) { item in
                        Toggle(
                            isOn: Binding(
                                get: { preview.selected.contains(item.id) },
                                set: { active in
                                    send(.setSelected(id: item.id, selected: active))
                                }
                            )
                        ) {
                            VStack(alignment: .leading) {
                                Text(item.name)
                                    .readerTypography(ReaderDesignMetrics.sourceRowTitle)
                                Text(item.groupName ?? item.id)
                                    .readerTypography(ReaderDesignMetrics.sourceStatusText)
                                    .foregroundStyle(theme.secondaryText)
                                    .lineLimit(1)
                                if item.exists {
                                    SourceStatusBadge(
                                        label: "将按当前版本更新",
                                        tone: .warning
                                    )
                                }
                            }
                        }
                        .padding(CGFloat(ReaderDesignMetrics.cardPadding))
                        .background(
                            theme.surface,
                            in: RoundedRectangle(cornerRadius: CGFloat(ReaderDesignMetrics.cardRadius))
                        )
                        .accessibilityIdentifier("source.import.choice.\(item.id)")
                    }
                    HStack {
                        Button("返回修改") { send(.backToInput) }
                            .buttonStyle(.bordered)
                        accentButton("确认导入") { requestConfirmation(preview) }
                            .disabled(!state.canConfirm)
                            .accessibilityIdentifier("source.import.confirm")
                    }
                }
            }
        }
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: CGFloat(ReaderDesignMetrics.spaceSmall)) {
            ReaderTaskProgress(
                title: state.batch.running ? "正在导入书源" : "书源导入结果",
                completed: state.batch.completed,
                failed: state.batch.failed,
                total: state.batch.total
            )
            .accessibilityIdentifier("source.import.result")
            if state.batch.unresolved {
                Text("\(state.batch.total) 项等待确认，可返回书源列表查看。")
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.secondaryText)
            }
            ForEach(state.batch.rows.filter { $0.status == .failed }) { row in
                Text(row.error.map { "\(row.name)：\($0)" } ?? "\(row.name)：导入未完成")
                    .readerTypography(ReaderDesignMetrics.rowDetail)
                    .foregroundStyle(theme.danger)
            }
            if !state.batch.running {
                accentButton("完成") { send(.done) }
                    .accessibilityIdentifier("source.import.done")
            }
        }
    }

    private func accentButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).foregroundStyle(theme.onAccent)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentFill)
    }

    private func requestConfirmation(_ preview: SourceImportPagePreviewUiState) {
        confirmationGeneration += 1
        let action = preview.strategy == .preserve
            ? "保留原有分组"
            : "应用所选分组策略"
        confirmation = ReaderConfirmation(
            title: "确认导入书源？",
            message: "将写入 \(preview.selected.count) 条书源并\(action)。"
                + "已存在的书源仅在版本仍与预览一致时更新。",
            confirmTitle: "确认导入",
            generation: confirmationGeneration,
            isDestructive: false,
            confirmAccessibilityIdentifier: "source.import.apply"
        )
    }

    private static let newGroupTarget = "__new__"
}
