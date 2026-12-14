import AppKit
import ObjectiveC

/// AppKit's public NSTouchBar API serves the foreground app. These private
/// selectors present a system-modal Touch Bar; runtime lookup keeps failures
/// harmless if a future macOS release removes them.
enum TouchBarPresenter {
    private typealias Present = @convention(c) (AnyClass, Selector, NSTouchBar, NSString?) -> Void
    private typealias Dismiss = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void
    private static let presentSelector = Selector(("presentSystemModalTouchBar:systemTrayItemIdentifier:"))
    private static let dismissSelector = Selector(("dismissSystemModalTouchBar:"))

    private static func implementation(_ selector: Selector) -> IMP? {
        class_getClassMethod(NSTouchBar.self, selector).map(method_getImplementation)
    }

    static func show(_ bar: NSTouchBar) {
        guard let imp = implementation(presentSelector) else { return }
        unsafeBitCast(imp, to: Present.self)(NSTouchBar.self, presentSelector, bar, nil)
    }

    static func hide(_ bar: NSTouchBar) {
        guard let imp = implementation(dismissSelector) else { return }
        unsafeBitCast(imp, to: Dismiss.self)(NSTouchBar.self, dismissSelector, bar)
    }
}
