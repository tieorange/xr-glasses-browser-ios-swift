import UIKit

/// Translates indirect pointer input (mouse/trackpad) received on the iPhone screen
/// into cursor movement and JS events delivered to the WKWebView on the external display.
@MainActor
final class PointerInputHandler: NSObject {

    private weak var browserVC: BrowserViewController?
    private weak var cursorOverlay: CursorOverlayView?

    private let externalBounds: CGRect

    /// Weak ref to the view gesture recognizers were attached to, used for cleanup in deinit.
    private weak var attachedView: UIView?
    /// All recognizers created by this handler so they can be removed on deinit.
    private var attachedRecognizers: [UIGestureRecognizer] = []

    init(
        browserVC: BrowserViewController,
        cursorOverlay: CursorOverlayView,
        externalBounds: CGRect
    ) {
        self.browserVC = browserVC
        self.cursorOverlay = cursorOverlay
        self.externalBounds = externalBounds
    }

    deinit {
        // Remove all recognizers this handler installed so they don't accumulate
        // when the handler is recreated after a disconnect/reconnect cycle.
        // @MainActor class deinit runs on the main actor — use assumeIsolated to make
        // the compiler aware of this and suppress the concurrency warning.
        let recognizers = attachedRecognizers
        let view = attachedView
        MainActor.assumeIsolated {
            recognizers.forEach { view?.removeGestureRecognizer($0) }
        }
    }

    /// Adds all gesture recognizers to the given view (the iPhone control panel's view).
    func attach(to view: UIView) {
        attachedView = view

        let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
        hover.cancelsTouchesInView = false
        view.addGestureRecognizer(hover)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleScroll(_:)))
        pan.cancelsTouchesInView = false
        pan.allowedScrollTypesMask = .all
        pan.delegate = self
        view.addGestureRecognizer(pan)

        attachedRecognizers = [hover, tap, pan]
    }

    // MARK: - Coordinate Mapping

    /// Maps a point in the phone view's coordinate space to the external screen's coordinate space.
    /// Reads the view's current bounds so it stays correct after layout changes.
    private func mapToExternal(_ point: CGPoint, in view: UIView) -> CGPoint {
        let phoneBounds = view.bounds
        guard phoneBounds.width > 0, phoneBounds.height > 0 else { return point }
        let x = (point.x / phoneBounds.width) * externalBounds.width
        let y = (point.y / phoneBounds.height) * externalBounds.height
        return CGPoint(x: x, y: y)
    }

    // MARK: - Gesture Handlers

    @objc private func handleHover(_ recognizer: UIHoverGestureRecognizer) {
        guard let view = recognizer.view else { return }
        let externalPoint = mapToExternal(recognizer.location(in: view), in: view)
        cursorOverlay?.moveCursor(to: externalPoint)
        browserVC?.injectPointerEvent(type: "mousemove", at: externalPoint)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended, let view = recognizer.view else { return }
        let externalPoint = mapToExternal(recognizer.location(in: view), in: view)
        browserVC?.injectPointerEvent(type: "mousedown", at: externalPoint)
        browserVC?.injectPointerEvent(type: "mouseup", at: externalPoint)
        browserVC?.injectPointerEvent(type: "click", at: externalPoint)
    }

    @objc private func handleScroll(_ recognizer: UIPanGestureRecognizer) {
        guard recognizer.state == .changed, let view = recognizer.view else { return }
        let externalPoint = mapToExternal(recognizer.location(in: view), in: view)
        let translation = recognizer.translation(in: view)
        // Negate: scroll up on trackpad → negative deltaY → page scrolls up.
        // Clamp to 300pt per event to prevent wild jumps from fast swipes.
        let clampedDeltaX = max(-300, min(300, -translation.x))
        let clampedDeltaY = max(-300, min(300, -translation.y))
        browserVC?.injectScrollEvent(at: externalPoint, deltaX: clampedDeltaX, deltaY: clampedDeltaY)
        recognizer.setTranslation(.zero, in: view)
    }
}

// MARK: - UIGestureRecognizerDelegate

extension PointerInputHandler: UIGestureRecognizerDelegate {
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        return true
    }
}
