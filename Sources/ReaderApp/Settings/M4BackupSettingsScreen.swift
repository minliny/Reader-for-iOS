import ReaderCoreBridge
import ReaderHost
import SwiftUI
import UniformTypeIdentifiers

struct M4BackupSettingsScreen: View {
    let service: M4BackupService
    @State private var password = ""
    @State private var selectedPackage: URL?
    @State private var exported: LibraryBackupExportReceipt?
    @State private var preview: M4LibraryPackageInspectData?
    @State private var message: String?
    @State private var importing = false
    @State private var sharing = false
    @State private var pendingOperation: String?

    var body: some View {
        Form {
            Section("密码") {
                SecureField("备份密码", text: $password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("密码只在当前操作中传给 Core，不会写入恢复记录。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("导出") {
                Button("导出当前书库") {
                    Task { await export() }
                }
                .disabled(password.isEmpty)
                if let exported {
                    LabeledContent("包 SHA-256", value: exported.packageSha256)
                        .font(.footnote)
                    Button("分享备份副本") { sharing = true }
                }
            }
            Section("恢复") {
                Button("选择备份包") { importing = true }
                if let selectedPackage {
                    Text(selectedPackage.lastPathComponent).lineLimit(1)
                    Button("预览包清单") { Task { await inspect(selectedPackage) } }
                    Button("应用并保留回滚点", role: .destructive) { Task { await restore(selectedPackage) } }
                        .disabled(password.isEmpty)
                }
                if pendingOperation != nil {
                    Button("继续未收口恢复") { Task { await resume() } }
                        .disabled(password.isEmpty)
                }
                if let preview {
                    Text("书籍 \(preview.counts.books) 本，书架 \(preview.counts.shelfEntries) 项")
                        .font(.footnote)
                }
            }
            if let message { Section { Text(message).foregroundStyle(.secondary) } }
        }
        .navigationTitle("本地备份")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .json], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result { selectedPackage = urls.first }
        }
        .sheet(isPresented: $sharing) {
            if let file = exported?.file { ReaderSystemShareSheet(file: file) }
        }
        .task {
            pendingOperation = try? await service.pendingJournal()
            if pendingOperation != nil { message = "检测到一项未收口的恢复操作，请输入原密码后继续。" }
        }
    }

    private func export() async {
        do {
            exported = try await service.export(password: password)
            message = "已生成只读备份副本。"
        } catch {
            message = "导出失败，请检查书库状态和密码。"
        }
    }

    private func inspect(_ package: URL) async {
        do {
            preview = try await service.inspect(package: package, password: password)
            message = "清单校验通过，可继续恢复。"
        } catch {
            preview = nil
            message = "备份包校验失败，原书库未改变。"
        }
    }

    private func restore(_ package: URL) async {
        do {
            let receipt = try await service.restore(package: package, password: password)
            message = receipt.status == .committedCurrent ? "恢复已提交。" : "恢复已提交，等待冷启核对。"
        } catch {
            message = "恢复失败，已尝试从物理回滚点恢复。"
        }
    }

    private func resume() async {
        do {
            let receipt = try await service.resumePending(password: password)
            message = receipt == nil ? "没有需要继续的恢复操作。" : "未收口恢复已继续并完成核对。"
            pendingOperation = try? await service.pendingJournal()
        } catch {
            message = "继续恢复失败，原书库保持受保护状态。"
        }
    }
}
