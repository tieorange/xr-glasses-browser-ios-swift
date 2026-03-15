import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    private var appDelegate: AppDelegate {
        UIApplication.shared.delegate as! AppDelegate
    }

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let browserState = appDelegate.browserState

        switch session.role {
        case .windowApplication:
            let win = UIWindow(windowScene: windowScene)
            win.rootViewController = ControlPanelViewController(browserState: browserState)
            win.makeKeyAndVisible()
            window = win

        case .windowExternalDisplayNonInteractive:
            let win = UIWindow(windowScene: windowScene)
            let externalVC = ExternalBrowserViewController(browserState: browserState)
            win.rootViewController = externalVC
            win.makeKeyAndVisible()
            window = win
            ExternalDisplayManager.shared.attach(window: win, viewController: externalVC)

        default:
            break
        }
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene,
              windowScene.session.role == .windowExternalDisplayNonInteractive else { return }
        ExternalDisplayManager.shared.detach()
    }
}
