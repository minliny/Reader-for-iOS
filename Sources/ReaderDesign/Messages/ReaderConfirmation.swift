import SwiftUI

public struct ReaderConfirmation: Sendable, Equatable {
    public let title: String
    public let message: String
    public let confirmTitle: String
    public let generation: Int
    public let isDestructive: Bool
    public let confirmAccessibilityIdentifier: String?

    public init(title: String, message: String, confirmTitle: String, generation: Int,
                isDestructive: Bool = true, confirmAccessibilityIdentifier: String? = nil) {
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.generation = generation
        self.isDestructive = isDestructive
        self.confirmAccessibilityIdentifier = confirmAccessibilityIdentifier
    }
}

public extension View {
    func readerConfirmation(_ confirmation: Binding<ReaderConfirmation?>,
                            onConfirm: @escaping (Int) -> Void) -> some View {
        modifier(ReaderConfirmationView(confirmation: confirmation, onConfirm: onConfirm))
    }
}

private struct ReaderConfirmationView: ViewModifier {
    @Binding var confirmation: ReaderConfirmation?
    let onConfirm: (Int) -> Void

    func body(content: Content) -> some View {
        let presented = Binding(
            get: { confirmation != nil },
            set: { if !$0 { confirmation = nil } }
        )
        content.alert(confirmation?.title ?? "", isPresented: presented, presenting: confirmation) { expected in
            Button("取消", role: .cancel) {}
            confirmationButton(for: expected)
        } message: { expected in
            Text(expected.message)
        }
    }

    @ViewBuilder
    private func confirmationButton(for confirmation: ReaderConfirmation) -> some View {
        let action = {
            guard self.confirmation?.generation == confirmation.generation else { return }
            onConfirm(confirmation.generation)
        }
        if confirmation.isDestructive, let identifier = confirmation.confirmAccessibilityIdentifier {
            Button(confirmation.confirmTitle, role: .destructive, action: action)
                .accessibilityIdentifier(identifier)
        } else if confirmation.isDestructive {
            Button(confirmation.confirmTitle, role: .destructive, action: action)
        } else if let identifier = confirmation.confirmAccessibilityIdentifier {
            Button(confirmation.confirmTitle, action: action)
                .accessibilityIdentifier(identifier)
        } else {
            Button(confirmation.confirmTitle, action: action)
        }
    }
}
