import UIKit
@preconcurrency import WebKit
import Combine

final class BrowserViewController: UIViewController {

    private(set) var webView: WKWebView!
    private let browserState: BrowserState
    private var cancellables = Set<AnyCancellable>()
    private var progressObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?

    init(browserState: BrowserState) {
        self.browserState = browserState
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupWebView()
        bindBrowserState()
    }

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 13_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Safari/605.1.15"
        webView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        progressObservation = webView.observe(\.estimatedProgress, options: .new) { [weak self] wv, _ in
            Task { @MainActor in
                self?.browserState.loadingProgress = wv.estimatedProgress
            }
        }
        loadingObservation = webView.observe(\.isLoading, options: .new) { [weak self] wv, _ in
            Task { @MainActor in
                self?.browserState.isLoading = wv.isLoading
            }
        }
    }

    private func bindBrowserState() {
        browserState.navigatePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in
                self?.webView.load(URLRequest(url: url))
            }
            .store(in: &cancellables)

        browserState.goBackPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.webView.goBack() }
            .store(in: &cancellables)

        browserState.goForwardPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.webView.goForward() }
            .store(in: &cancellables)

        browserState.reloadPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.webView.reload() }
            .store(in: &cancellables)

        browserState.stopPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.webView.stopLoading() }
            .store(in: &cancellables)
    }

    // MARK: - JS Event Injection

    @MainActor
    func injectPointerEvent(type: String, at point: CGPoint) {
        guard point.x.isFinite && point.y.isFinite else { return }
        let js = """
        (function() {
            var el = document.elementFromPoint(\(point.x), \(point.y));
            if (!el) return;
            var evt = new MouseEvent('\(type)', {
                bubbles: true, cancelable: true, view: window,
                clientX: \(point.x), clientY: \(point.y),
                screenX: \(point.x), screenY: \(point.y)
            });
            el.dispatchEvent(evt);
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    @MainActor
    func injectScrollEvent(at point: CGPoint, deltaX: CGFloat, deltaY: CGFloat) {
        guard point.x.isFinite && point.y.isFinite else { return }
        let js = """
        (function() {
            var el = document.elementFromPoint(\(point.x), \(point.y));
            if (!el) return;
            var evt = new WheelEvent('wheel', {
                bubbles: true, cancelable: true, view: window,
                clientX: \(point.x), clientY: \(point.y),
                deltaX: \(deltaX), deltaY: \(deltaY),
                deltaMode: 0
            });
            el.dispatchEvent(evt);
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func loadURL(_ url: URL) {
        webView.load(URLRequest(url: url))
    }
}

// MARK: - WKNavigationDelegate

extension BrowserViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        browserState.currentURL = webView.url
        browserState.canGoBack = webView.canGoBack
        browserState.canGoForward = webView.canGoForward
        browserState.navigationError = nil
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        browserState.canGoBack = webView.canGoBack
        browserState.canGoForward = webView.canGoForward
        browserState.navigationError = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        // Ignore cancelled navigation (e.g. user tapped Stop)
        guard nsError.code != NSURLErrorCancelled else { return }
        browserState.navigationError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled else { return }
        browserState.navigationError = error.localizedDescription
        browserState.currentURL = webView.url
        browserState.canGoBack = webView.canGoBack
        browserState.canGoForward = webView.canGoForward
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        decisionHandler(.allow)
    }
}

// MARK: - WKUIDelegate

extension BrowserViewController: WKUIDelegate {

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
