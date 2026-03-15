import Foundation
import Combine

@MainActor
final class BrowserState: ObservableObject {
    @Published var currentURL: URL? = nil
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var isLoading: Bool = false
    @Published var loadingProgress: Double = 0
    @Published var navigationError: String? = nil

    let navigatePublisher = PassthroughSubject<URL, Never>()
    let goBackPublisher = PassthroughSubject<Void, Never>()
    let goForwardPublisher = PassthroughSubject<Void, Never>()
    let reloadPublisher = PassthroughSubject<Void, Never>()
    let stopPublisher = PassthroughSubject<Void, Never>()

    func navigate(to urlString: String) {
        var normalized = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !normalized.contains("://") {
            normalized = "https://" + normalized
        }
        guard let url = URL(string: normalized) else { return }
        navigationError = nil
        navigatePublisher.send(url)
    }

    func goBack() { goBackPublisher.send() }
    func goForward() { goForwardPublisher.send() }
    func reload() { reloadPublisher.send() }
    func stop() { stopPublisher.send() }
}
