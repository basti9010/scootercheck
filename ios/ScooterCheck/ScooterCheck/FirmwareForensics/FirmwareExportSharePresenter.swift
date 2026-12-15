import UIKit

/// Presents `UIActivityViewController` from the topmost view controller so the
/// share sheet appears immediately even inside a nested `fullScreenCover`.
///
/// Root cause addressed: presenting synchronously during a SwiftUI `@State`
/// mutation (e.g. `exportBusy`) can defer or drop the activity sheet until the
/// cover dismisses. We always hop to the next main-queue turn and report success
/// only from UIKit's presentation completion.
enum FirmwareExportSharePresenter {
    /// Schedules presentation on the next main run-loop turn so SwiftUI can
    /// finish applying state before UIKit presents.
    @MainActor
    static func present(items: [Any], completion: ((Bool) -> Void)? = nil) {
        guard !items.isEmpty else {
            completion?(false)
            return
        }
        DispatchQueue.main.async {
            presentNow(items: items, completion: completion)
        }
    }

    /// Immediate presentation (tests / callers that already yielded).
    @MainActor
    static func presentNow(items: [Any], completion: ((Bool) -> Void)? = nil) {
        guard !items.isEmpty else {
            completion?(false)
            return
        }
        guard let host = presentationHost() else {
            completion?(false)
            return
        }
        if host.presentedViewController is UIActivityViewController {
            completion?(true)
            return
        }
        if let existing = host.presentedViewController {
            // Present from the already-presented child (e.g. nested modal).
            presentActivity(from: existing, items: items, completion: completion)
            return
        }
        presentActivity(from: host, items: items, completion: completion)
    }

    @MainActor
    private static func presentActivity(
        from host: UIViewController,
        items: [Any],
        completion: ((Bool) -> Void)?
    ) {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.excludedActivityTypes = [.addToReadingList, .assignToContact]
        if let pop = controller.popoverPresentationController {
            pop.sourceView = host.view
            pop.sourceRect = CGRect(
                x: host.view.bounds.midX,
                y: host.view.bounds.midY,
                width: 1,
                height: 1
            )
            pop.permittedArrowDirections = []
        }
        guard host.view.window != nil || host.presentedViewController == nil else {
            completion?(false)
            return
        }
        host.present(controller, animated: true) {
            let ok = controller.presentingViewController != nil
                || host.presentedViewController is UIActivityViewController
            completion?(ok)
        }
    }

    /// Deepest VC suitable for presenting (walks nav/tab/presented).
    @MainActor
    static func topViewController(base: UIViewController? = nil) -> UIViewController? {
        let resolvedBase: UIViewController? = {
            if let base { return base }
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                if let key = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController {
                    return key
                }
            }
            return scenes.flatMap(\.windows).first { $0.isHidden == false }?.rootViewController
        }()
        if let nav = resolvedBase as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = resolvedBase as? UITabBarController {
            return topViewController(base: tab.selectedViewController)
        }
        if let presented = resolvedBase?.presentedViewController {
            return topViewController(base: presented)
        }
        return resolvedBase
    }

    /// Prefer a host that is not mid-transition; falls back to top VC.
    @MainActor
    static func presentationHost() -> UIViewController? {
        guard let top = topViewController() else { return nil }
        if top.isBeingDismissed || top.isBeingPresented {
            return top.parent ?? top
        }
        return top
    }
}
