import LinkPresentation
import UIKit

/// What the user chose to share.
enum SharePayload {
    case photo(UIImage)
    case clip(URL)
    /// The restaurant's App Clip link.
    case link(URL)
}

/// Presents the standard iOS share sheet (Apple HIG: use the system sheet, not custom social
/// buttons). Instagram, X, Threads, Reddit, Messages, AirDrop and Save to Photos appear
/// automatically for whatever the user has installed. Only the media is shared — no extra text
/// item — so image/video-only share extensions (e.g. Instagram) are never filtered out.
@MainActor
enum SharePresenter {
    static func present(_ payload: SharePayload, title: String, icon: UIImage?, onDismiss: @escaping () -> Void) {
        let item = ShareItemSource(payload: payload, title: title, icon: icon)
        let controller = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        controller.excludedActivityTypes = [.assignToContact, .addToReadingList, .print, .openInIBooks]
        controller.completionWithItemsHandler = { _, _, _, _ in
            onDismiss()
        }
        guard let presenter = topViewController() else {
            onDismiss()
            return
        }
        controller.popoverPresentationController?.sourceView = presenter.view
        presenter.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

/// Supplies the media plus rich share-sheet header metadata (dish name + preview).
private final class ShareItemSource: NSObject, UIActivityItemSource {
    private let payload: SharePayload
    private let title: String
    private let icon: UIImage?

    init(payload: SharePayload, title: String, icon: UIImage?) {
        self.payload = payload
        self.title = title
        self.icon = icon
    }

    private var item: Any {
        switch payload {
        case .photo(let image): return image
        case .clip(let url): return url
        case .link(let url): return url
        }
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        item
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        item
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        title
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        let preview: UIImage?
        switch payload {
        case .photo(let image): preview = image
        case .clip: preview = icon
        case .link(let url):
            metadata.url = url
            metadata.originalURL = url
            preview = icon
        }
        if let preview {
            metadata.imageProvider = NSItemProvider(object: preview)
            metadata.iconProvider = NSItemProvider(object: preview)
        }
        return metadata
    }
}
