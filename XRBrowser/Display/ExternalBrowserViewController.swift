import UIKit

final class ExternalBrowserViewController: UIViewController {

    private(set) var browserVC: BrowserViewController
    private(set) var cursorOverlay: CursorOverlayView

    init(browserState: BrowserState) {
        self.browserVC = BrowserViewController(browserState: browserState)
        self.cursorOverlay = CursorOverlayView()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupBrowserVC()
        setupCursorOverlay()
        loadDefaultPage()
    }

    private func setupBrowserVC() {
        addChild(browserVC)
        browserVC.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(browserVC.view)
        NSLayoutConstraint.activate([
            browserVC.view.topAnchor.constraint(equalTo: view.topAnchor),
            browserVC.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            browserVC.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            browserVC.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        browserVC.didMove(toParent: self)
    }

    private func setupCursorOverlay() {
        cursorOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cursorOverlay)
        view.bringSubviewToFront(cursorOverlay)
        NSLayoutConstraint.activate([
            cursorOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            cursorOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            cursorOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cursorOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func loadDefaultPage() {
        if let url = URL(string: "https://google.com") {
            browserVC.loadURL(url)
        }
    }
}
