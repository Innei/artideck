import ArtideckKit
import UIKit
import WebKit

final class WebContentViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
  private let artifact: Artifact
  private let link: ArtifactLink
  private let dataStore: WKWebsiteDataStore
  private let follow: (URL, UIViewController) -> Void
  private var webView: WKWebView!
  private let spinner = UIActivityIndicatorView(style: .medium)
  private var failure: UIViewController?

  init(artifact: Artifact, link: ArtifactLink, dataStore: WKWebsiteDataStore, follow: @escaping (URL, UIViewController) -> Void) {
    self.artifact = artifact
    self.link = link
    self.dataStore = dataStore
    self.follow = follow
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  var viewURL: URL {
    var parts = URLComponents(url: Cloud.origin.appending(path: "a/\(link.id)/view"), resolvingAgainstBaseURL: false)!
    if let key = link.key { parts.queryItems = [URLQueryItem(name: "key", value: key)] }
    return parts.url!
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.title = artifact.title
    navigationItem.largeTitleDisplayMode = .never
    let share = UIAction(title: String(localized: "artifact.share"), image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in self?.share() }
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      image: UIImage(systemName: "ellipsis"),
      menu: UIMenu(children: [UIMenu(options: .displayInline, children: [share]), ArtifactMenu.make(link: link)])
    )
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = dataStore
    configuration.allowsInlineMediaPlayback = true
    webView = WKWebView(frame: .zero, configuration: configuration)
    webView.isOpaque = false
    webView.backgroundColor = Palette.background
    webView.navigationDelegate = self
    webView.uiDelegate = self
    webView.allowsBackForwardNavigationGestures = false
    webView.translatesAutoresizingMaskIntoConstraints = false
    spinner.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(webView)
    view.addSubview(spinner)
    NSLayoutConstraint.activate([
      webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
    load()
  }

  private func load() {
    failure?.willMove(toParent: nil)
    failure?.view.removeFromSuperview()
    failure?.removeFromParent()
    failure = nil
    spinner.startAnimating()
    webView.load(URLRequest(url: viewURL))
  }

  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
    guard action.targetFrame?.isMainFrame ?? false, let url = action.request.url, url.scheme == "https" || url.scheme == "http" else { return .allow }
    if url.host() == Cloud.host, url.path() == viewURL.path() { return .allow }
    if action.navigationType == .other, url.host() == Cloud.host { return .allow }
    open(url)
    return .cancel
  }

  func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    if let url = action.request.url { open(url) }
    return nil
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    spinner.stopAnimating()
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
    fail(error)
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
    fail(error)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    load()
  }

  private func open(_ url: URL) {
    if ArtifactLink(url: url) != nil { follow(url, self) } else { UIApplication.shared.open(url) }
  }

  private func fail(_ error: any Error) {
    spinner.stopAnimating()
    if (error as? URLError)?.code == .cancelled || (error as NSError).code == NSURLErrorCancelled { return }
    let page = MessageViewController(MessageContent(
      symbol: "exclamationmark.triangle",
      title: String(localized: "access.failed.title"),
      body: String(localized: "access.failed.body"),
      primary: MessageAction(title: String(localized: "access.retry")) { [weak self] in self?.load() },
      secondary: MessageAction(title: String(localized: "access.openInSafari")) { [link] in UIApplication.shared.open(link.webURL) }
    ))
    addChild(page)
    page.view.frame = view.bounds
    page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(page.view)
    page.didMove(toParent: self)
    failure = page
  }

  private func share() {
    let sheet = UIActivityViewController(activityItems: [link.webURL], applicationActivities: nil)
    sheet.popoverPresentationController?.sourceItem = navigationItem.rightBarButtonItem
    present(sheet, animated: true)
  }
}
