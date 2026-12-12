import ReaderDesign
import SwiftUI

struct SourceManagementTaskUiState: Sendable, Equatable {
    let title: String
    let completed: Int
    let failed: Int
    let total: Int
}

struct SourceManagementPageUiState: Sendable, Equatable {
    let catalog: SourceCatalogPageUiState?
    let loadFailed: Bool
    let reloadGeneration: Int
    let recovery: SourceCatalogRecoveryUiState?
    let task: SourceManagementTaskUiState?
}

enum SourceManagementPageIntent: Sendable, Equatable {
    case catalog(SourceCatalogPageIntent)
    case retry(Int)
}

struct SourceManagementPage: View {
    let state: SourceManagementPageUiState
    let send: (SourceManagementPageIntent) -> Void

    var body: some View {
        Group {
            if let catalog = state.catalog {
                SourceCatalogPage(
                    state: catalog,
                    send: { send(.catalog($0)) }
                )
            } else {
                loadingPage
            }
        }
        .navigationTitle("书源管理")
        .navigationBarTitleDisplayMode(.inline)
        .readerNavigationBar()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("source.catalog")
        .safeAreaInset(edge: .bottom) {
            if let task = state.task {
                ReaderTaskProgress(
                    title: task.title,
                    completed: task.completed,
                    failed: task.failed,
                    total: task.total
                )
                .padding(CGFloat(ReaderDesignMetrics.screenInset))
            }
        }
    }

    private var loadingPage: some View {
        ReaderPageScaffold(
            "",
            overlayState: state.recovery == nil ? .hidden : .passive
        ) {
            PageState(
                state: state.loadFailed
                    ? .failed("无法读取书源", actionGeneration: state.reloadGeneration)
                    : .loading
            ) { generation in
                send(.retry(generation))
            }
        } boundedOverlay: {
            if let recovery = state.recovery {
                RecoveryNotice(
                    title: "需要核对书源操作",
                    message: "上一次变更尚未确认，核对前会保留已有书源。",
                    generation: recovery.generation,
                    action: .init(
                        title: "核对原操作",
                        generation: recovery.generation
                    ),
                    availability: recovery.available
                ) { generation, action in
                    send(.catalog(.recover(generation: generation, action: action)))
                }
                .padding(CGFloat(ReaderDesignMetrics.spaceSmall))
            }
        }
    }
}
