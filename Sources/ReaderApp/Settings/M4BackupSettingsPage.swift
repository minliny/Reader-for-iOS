import ReaderDesign
import SwiftUI

struct M4BackupExportUiState: Sendable, Equatable {
    let packageSha256: String
    let verifiedOriginalCount: Int
    let verifiedOriginalByteLength: Int64
    let missingOriginalCount: Int
    let unavailableOriginalCount: Int
    let invalidOriginalCount: Int
    let missingDescriptorCount: Int
}

struct M4BackupPreviewUiState: Sendable, Equatable {
    let packageSha256: String
    let bookCount: Int64
    let shelfCount: Int64
}

enum M4BackupOriginalStateUiState: String, Sendable {
    case verified, unincluded, missingDescriptor, missing, unavailable, invalid
}

struct M4BackupOriginalUiState: Identifiable, Sendable, Equatable {
    let bookId: String
    let fileName: String?
    let sourceFormat: String?
    let byteLength: Int64?
    let sha256: String?
    let state: M4BackupOriginalStateUiState
    let verifiedByteLength: Int64?
    let verifiedSha256: String?
    let selectedFileName: String?

    var id: String { bookId }
}

struct M4BackupRestoreResourceUiState: Identifiable, Sendable, Equatable {
    let bookId: String
    let status: String

    var id: String { bookId }
}

struct M4BackupRestoreReceiptUiState: Sendable, Equatable {
    let status: String
    let finalizedCount: Int
    let unavailableCount: Int
    let resources: [M4BackupRestoreResourceUiState]
}

enum M4BackupPendingDecisionReasonUiState: String, Sendable, Equatable {
    case liveDatabaseChanged
    case dispatchedNotCommitted
    case dispatchedUnknown
    case missingLegacyAuthorization

    var title: String {
        switch self {
        case .liveDatabaseChanged:
            return "备份后书库已发生新写入"
        case .dispatchedNotCommitted:
            return "上次回滚尚未提交"
        case .dispatchedUnknown:
            return "无法确认上次回滚是否完成"
        case .missingLegacyAuthorization:
            return "缺少自动回滚授权信息"
        }
    }
}

struct M4BackupPendingDecisionUiState: Sendable, Equatable {
    let reason: M4BackupPendingDecisionReasonUiState
    let message: String
    let canExplicitRollback: Bool
    let canKeepCurrentLibrary: Bool
}

struct M4BackupSettingsPageUiState: Sendable, Equatable {
    var packageName: String?
    var exported: M4BackupExportUiState?
    var preview: M4BackupPreviewUiState?
    var originals: [M4BackupOriginalUiState] = []
    var restoreReceipt: M4BackupRestoreReceiptUiState?
    var pendingDecision: M4BackupPendingDecisionUiState?
    var message: String?
    var hasPendingOperation = false
    var canRestore = false
    var isBusy = false
}

enum M4BackupSettingsPageIntent: Sendable, Equatable {
    case refresh
    case export(password: String)
    case choosePackage
    case inspect(password: String)
    case restore(password: String)
    case resume(password: String)
    case requestExplicitRollback
    case keepCurrentLibrary
    case share
    case chooseOriginal(bookId: String)
    case removeOriginal(bookId: String)
}

struct M4BackupSettingsPage: View {
    let state: M4BackupSettingsPageUiState
    let send: (M4BackupSettingsPageIntent) -> Void
    @State private var password = ""
    @Environment(\.readerTheme) private var theme

    var body: some View {
        ReaderPageScaffold("") {
            Form {
                passwordSection
                if let decision = state.pendingDecision {
                    pendingDecisionSection(decision)
                }
                exportSection
                restoreSection
                if !state.originals.isEmpty {
                    originalsSection
                }
                if let receipt = state.restoreReceipt {
                    receiptSection(receipt)
                }
                if let message = state.message {
                    Section {
                        Text(message)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
            }
            .refreshable {
                send(.refresh)
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
        }
    }

    private var passwordSection: some View {
        Section("密码") {
            SecureField("备份密码", text: $password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            Text("密码只在当前操作中传给 Core，不会写入恢复记录。")
                .font(.footnote)
                .foregroundStyle(theme.secondaryText)
        }
    }

    private var exportSection: some View {
        Section("导出") {
            Button("导出当前书库") {
                send(.export(password: password))
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .disabled(state.isBusy || password.isEmpty)
            if let exported = state.exported {
                LabeledContent("包 SHA-256", value: exported.packageSha256)
                    .font(.footnote)
                LabeledContent(
                    "已核对本机原件",
                    value: "\(exported.verifiedOriginalCount) 本"
                )
                LabeledContent(
                    "已核对原书字节",
                    value: "\(exported.verifiedOriginalByteLength) bytes"
                )
                if exported.missingOriginalCount > 0 {
                    LabeledContent(
                        "原书缺失",
                        value: "\(exported.missingOriginalCount) 本"
                    )
                }
                if exported.unavailableOriginalCount > 0 {
                    LabeledContent(
                        "原书不可读",
                        value: "\(exported.unavailableOriginalCount) 本"
                    )
                }
                if exported.invalidOriginalCount > 0 {
                    LabeledContent(
                        "原书无效",
                        value: "\(exported.invalidOriginalCount) 本"
                    )
                }
                LabeledContent(
                    "缺少原书描述",
                    value: "\(exported.missingDescriptorCount) 本"
                )
                Text("包内仍只含元数据。“已核对”表示本机留存原件的长度与 SHA-256 已通过，不代表原书字节已放进备份包。")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
                Button("分享备份副本") {
                    send(.share)
                }
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                .disabled(state.isBusy)
            }
        }
    }

    private var restoreSection: some View {
        Section("恢复") {
            Button("选择备份包") {
                send(.choosePackage)
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .disabled(state.isBusy)
            if let packageName = state.packageName {
                Text(packageName).lineLimit(1)
                Button("预览包清单") {
                    send(.inspect(password: password))
                }
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                .disabled(state.isBusy)
                Button("应用并保留回滚点", role: .destructive) {
                    send(.restore(password: password))
                }
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                .disabled(state.isBusy || password.isEmpty || !state.canRestore)
            }
            if state.hasPendingOperation, state.pendingDecision == nil {
                Button("继续未收口恢复") {
                    send(.resume(password: password))
                }
                .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                .disabled(state.isBusy || password.isEmpty)
            }
            Button("刷新恢复状态") {
                send(.refresh)
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .disabled(state.isBusy)
            .accessibilityIdentifier("m4-backup-refresh-status")
            if let preview = state.preview {
                Text("书籍 \(preview.bookCount) 本，书架 \(preview.shelfCount) 项")
                    .font(.footnote)
                Text("包内不含原书字节；下列未包含项可在本次恢复中按 SHA/长度重新关联。")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private var originalsSection: some View {
        Section("原书文件") {
            ForEach(state.originals) { item in
                originalRow(item)
            }
            let selected = state.originals.count { $0.selectedFileName != nil }
            if selected > 0 {
                Text("已选择 \(selected) 本，恢复回执会逐本列出 finalized/unincluded/missingDescriptor。")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private func originalRow(_ item: M4BackupOriginalUiState) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.bookId).font(.caption).lineLimit(1)
            if let format = item.sourceFormat, let length = item.byteLength {
                Text("\(item.fileName ?? "original.\(format)") · \(format) · \(length) bytes")
                    .font(.footnote)
            }
            if let sha = item.sha256 {
                Text("SHA-256 \(sha)")
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }
            switch item.state {
            case .missingDescriptor:
                Text("缺少原书描述（missingDescriptor）：无法安全重关联。")
                    .font(.footnote)
                    .foregroundStyle(theme.warning)
            case .unincluded:
                Text("未包含原书字节（unincluded）：需要重新选择原书文件。")
                    .font(.footnote)
                    .foregroundStyle(theme.warning)
                if let selected = item.selectedFileName {
                    Text("已选择：\(selected)")
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryText)
                    Button("移除选择") {
                        send(.removeOriginal(bookId: item.bookId))
                    }
                    .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                    .disabled(state.isBusy)
                } else {
                    Button("选择原书文件") {
                        send(.chooseOriginal(bookId: item.bookId))
                    }
                    .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
                    .disabled(state.isBusy)
                }
            case .verified:
                Text("本机留存原书已按长度与 SHA-256 核对（verified）；原书字节仍在包外。")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            case .missing:
                Text("本机留存原书缺失（missing）：无法核对原书字节。")
                    .font(.footnote)
                    .foregroundStyle(theme.warning)
            case .unavailable:
                Text("本机留存原书不可读取（unavailable）：请检查文件可用性。")
                    .font(.footnote)
                    .foregroundStyle(theme.warning)
            case .invalid:
                Text("本机留存原书长度或 SHA-256 无效（invalid）：不会当作已验证原件。")
                    .font(.footnote)
                    .foregroundStyle(theme.warning)
            }
            if let bytes = item.verifiedByteLength, let sha = item.verifiedSha256 {
                Text("实际核对：\(bytes) bytes · \(sha)")
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }
        }
    }

    private func pendingDecisionSection(
        _ decision: M4BackupPendingDecisionUiState
    ) -> some View {
        Section("回滚需要确认") {
            Text(decision.reason.title)
                .font(.headline)
            Text(decision.message)
                .font(.footnote)
                .foregroundStyle(theme.warning)
            Text("若选择「重新观察并确认回滚」，系统将重新观察当前书库，备份之后的更改将被丢弃。")
                .font(.footnote)
                .foregroundStyle(theme.secondaryText)
            Button("重新观察并确认回滚", role: .destructive) {
                send(.requestExplicitRollback)
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .disabled(state.isBusy || !decision.canExplicitRollback)
            .accessibilityIdentifier("m4-backup-explicit-rollback")
            Button("保留当前书库") {
                send(.keepCurrentLibrary)
            }
            .frame(minHeight: CGFloat(ReaderDesignMetrics.minimumActionTarget))
            .disabled(state.isBusy || !decision.canKeepCurrentLibrary)
            .accessibilityIdentifier("m4-backup-keep-current")
        }
    }

    private func receiptSection(_ receipt: M4BackupRestoreReceiptUiState) -> some View {
        Section("恢复回执") {
            LabeledContent("状态", value: receipt.status)
            LabeledContent("已收口原书", value: "\(receipt.finalizedCount) 本")
            LabeledContent("未收口原书", value: "\(receipt.unavailableCount) 本")
            ForEach(receipt.resources) { resource in
                VStack(alignment: .leading, spacing: 2) {
                    Text(resource.bookId).font(.caption).lineLimit(1)
                    Text(resource.status)
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }
}
