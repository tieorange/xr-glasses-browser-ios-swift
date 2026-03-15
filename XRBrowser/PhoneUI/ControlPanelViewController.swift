import UIKit
import Combine

final class ControlPanelViewController: UIViewController {

    private let browserState: BrowserState
    private var cancellables = Set<AnyCancellable>()
    private var pointerInputHandler: PointerInputHandler?

    // MARK: - UI Elements

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.text = "XR Browser"
        l.font = .systemFont(ofSize: 18, weight: .semibold)
        l.textColor = .white
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    private let urlField: UITextField = {
        let f = UITextField()
        f.placeholder = "Enter URL or search"
        f.keyboardType = .URL
        f.autocapitalizationType = .none
        f.autocorrectionType = .no
        f.returnKeyType = .go
        f.clearButtonMode = .whileEditing
        f.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        f.textColor = .white
        f.attributedPlaceholder = NSAttributedString(
            string: "Enter URL or search",
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.4)]
        )
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        f.leftViewMode = .always
        f.layer.cornerRadius = 8
        f.translatesAutoresizingMaskIntoConstraints = false
        return f
    }()

    private let progressView: UIProgressView = {
        let p = UIProgressView(progressViewStyle: .bar)
        p.progressTintColor = UIColor.systemBlue
        p.trackTintColor = UIColor.clear
        p.layer.cornerRadius = 4
        p.clipsToBounds = true
        p.isHidden = true
        p.translatesAutoresizingMaskIntoConstraints = false
        return p
    }()

    private let backButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "◀"
        config.baseForegroundColor = .white
        config.baseBackgroundColor = UIColor.white.withAlphaComponent(0.15)
        config.cornerStyle = .medium
        let b = UIButton(configuration: config)
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }()

    private let forwardButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "▶"
        config.baseForegroundColor = .white
        config.baseBackgroundColor = UIColor.white.withAlphaComponent(0.15)
        config.cornerStyle = .medium
        let b = UIButton(configuration: config)
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }()

    private let reloadButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.title = "↺"
        config.baseForegroundColor = .white
        config.baseBackgroundColor = UIColor.white.withAlphaComponent(0.15)
        config.cornerStyle = .medium
        let b = UIButton(configuration: config)
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }()

    private let statusLabel: UILabel = {
        let l = UILabel()
        l.text = "Connect XR glasses via USB-C to begin"
        l.font = .systemFont(ofSize: 13)
        l.textColor = UIColor.white.withAlphaComponent(0.5)
        l.textAlignment = .center
        l.numberOfLines = 2
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    private let pointerHintLabel: UILabel = {
        let l = UILabel()
        l.text = "Move mouse/trackpad over this screen to control the cursor"
        l.font = .systemFont(ofSize: 11)
        l.textColor = UIColor.white.withAlphaComponent(0.35)
        l.textAlignment = .center
        l.numberOfLines = 2
        l.isHidden = true  // shown only when glasses are connected
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }()

    // MARK: - Init

    init(browserState: BrowserState) {
        self.browserState = browserState
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)
        setupLayout()
        setupActions()
        bindBrowserState()
        observeExternalDisplay()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setupPointerHandler()
    }

    // MARK: - Layout

    private func setupLayout() {
        let buttonStack = UIStackView(arrangedSubviews: [backButton, forwardButton, reloadButton])
        buttonStack.axis = .horizontal
        buttonStack.spacing = 12
        buttonStack.translatesAutoresizingMaskIntoConstraints = false

        [titleLabel, urlField, progressView, buttonStack, statusLabel, pointerHintLabel].forEach {
            view.addSubview($0)
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            urlField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            urlField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            urlField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            urlField.heightAnchor.constraint(equalToConstant: 44),

            progressView.topAnchor.constraint(equalTo: urlField.bottomAnchor, constant: 2),
            progressView.leadingAnchor.constraint(equalTo: urlField.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: urlField.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 3),

            buttonStack.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 14),
            buttonStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            backButton.widthAnchor.constraint(equalToConstant: 60),
            backButton.heightAnchor.constraint(equalToConstant: 44),
            forwardButton.widthAnchor.constraint(equalToConstant: 60),
            forwardButton.heightAnchor.constraint(equalToConstant: 44),
            reloadButton.widthAnchor.constraint(equalToConstant: 60),
            reloadButton.heightAnchor.constraint(equalToConstant: 44),

            statusLabel.topAnchor.constraint(equalTo: buttonStack.bottomAnchor, constant: 30),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            pointerHintLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),
            pointerHintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            pointerHintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])
    }

    // MARK: - Actions

    private func setupActions() {
        urlField.delegate = self
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(forwardTapped), for: .touchUpInside)
        reloadButton.addTarget(self, action: #selector(reloadOrStopTapped), for: .touchUpInside)
    }

    @objc private func backTapped() { browserState.goBack() }
    @objc private func forwardTapped() { browserState.goForward() }

    @objc private func reloadOrStopTapped() {
        if browserState.isLoading {
            browserState.stop()
        } else {
            browserState.reload()
        }
    }

    // MARK: - Combine Bindings

    private func bindBrowserState() {
        browserState.$canGoBack
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.backButton.isEnabled = $0 }
            .store(in: &cancellables)

        browserState.$canGoForward
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.forwardButton.isEnabled = $0 }
            .store(in: &cancellables)

        browserState.$currentURL
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in
                self?.urlField.text = url?.absoluteString
            }
            .store(in: &cancellables)

        browserState.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] loading in
                guard let self else { return }
                var config = reloadButton.configuration ?? UIButton.Configuration.filled()
                config.title = loading ? "✕" : "↺"
                reloadButton.configuration = config
                progressView.isHidden = !loading
                if !loading { progressView.setProgress(0, animated: false) }
            }
            .store(in: &cancellables)

        browserState.$loadingProgress
            .receive(on: DispatchQueue.main)
            .sink { [weak self] progress in
                self?.progressView.setProgress(Float(progress), animated: true)
            }
            .store(in: &cancellables)

        browserState.$navigationError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                guard let self, let error else { return }
                showNavigationError(error)
            }
            .store(in: &cancellables)
    }

    // MARK: - Error Feedback

    private func showNavigationError(_ message: String) {
        let originalBackground = urlField.backgroundColor
        UIView.animate(withDuration: 0.15) {
            self.urlField.backgroundColor = UIColor.systemRed.withAlphaComponent(0.3)
        } completion: { _ in
            UIView.animate(withDuration: 0.3, delay: 2.5) {
                self.urlField.backgroundColor = originalBackground
            }
        }
        // Show error as placeholder text briefly
        urlField.attributedPlaceholder = NSAttributedString(
            string: message,
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.6)]
        )
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.urlField.attributedPlaceholder = NSAttributedString(
                string: "Enter URL or search",
                attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.4)]
            )
        }
    }

    // MARK: - External Display

    private func observeExternalDisplay() {
        ExternalDisplayManager.shared.isConnectedPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] connected in
                guard let self else { return }
                statusLabel.text = connected
                    ? "Glasses connected ✓"
                    : "Connect XR glasses via USB-C to begin"
                statusLabel.textColor = connected
                    ? UIColor.systemGreen
                    : UIColor.white.withAlphaComponent(0.5)
                pointerHintLabel.isHidden = !connected
                if connected {
                    setupPointerHandler()
                } else {
                    pointerInputHandler = nil
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Pointer Input

    private func setupPointerHandler() {
        guard pointerInputHandler == nil,
              let externalVC = ExternalDisplayManager.shared.externalBrowserVC,
              let externalWindow = ExternalDisplayManager.shared.externalWindow else { return }

        let handler = PointerInputHandler(
            browserVC: externalVC.browserVC,
            cursorOverlay: externalVC.cursorOverlay,
            externalBounds: externalWindow.bounds
        )
        handler.attach(to: view)
        pointerInputHandler = handler
    }
}

// MARK: - UITextFieldDelegate

extension ControlPanelViewController: UITextFieldDelegate {

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        guard let text = textField.text, !text.isEmpty else { return false }
        browserState.navigate(to: text)
        textField.resignFirstResponder()
        return true
    }
}
