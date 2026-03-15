import UIKit
import Combine

/// Tracks the lifecycle of the external display window/scene.
/// Owns a strong reference to the external UIWindow so it is not deallocated.
@MainActor
final class ExternalDisplayManager {

    static let shared = ExternalDisplayManager()

    private(set) var externalWindow: UIWindow?
    private(set) var externalBrowserVC: ExternalBrowserViewController?

    /// Fires true when an external display is connected.
    let isConnectedPublisher = CurrentValueSubject<Bool, Never>(false)

    private init() {
        // UIScreen notifications as fallback for older lifecycle paths
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenDidConnect(_:)),
            name: UIScreen.didConnectNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenDidDisconnect(_:)),
            name: UIScreen.didDisconnectNotification,
            object: nil
        )
    }

    /// Called from SceneDelegate when an external scene connects.
    func attach(window: UIWindow, viewController: ExternalBrowserViewController) {
        externalWindow = window
        externalBrowserVC = viewController
        isConnectedPublisher.send(true)
    }

    /// Called from SceneDelegate when the external scene disconnects.
    func detach() {
        externalWindow = nil
        externalBrowserVC = nil
        isConnectedPublisher.send(false)
    }

    // MARK: - UIScreen fallback notifications

    @objc private func screenDidConnect(_ notification: Notification) {
        // Scene lifecycle handles the actual setup; this is just for logging/fallback
    }

    @objc private func screenDidDisconnect(_ notification: Notification) {
        if externalWindow == nil {
            isConnectedPublisher.send(false)
        }
    }
}
