import SwiftUI
import UIKit

public struct ReaderSystemShareSheet: UIViewControllerRepresentable {
    public let file: URL
    public let completion: ((UIActivity.ActivityType?, Bool) -> Void)?

    public init(file: URL, completion: ((UIActivity.ActivityType?, Bool) -> Void)? = nil) {
        self.file = file
        self.completion = completion
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        controller.completionWithItemsHandler = { type, completed, _, _ in
            completion?(type, completed)
        }
        return controller
    }

    public func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
