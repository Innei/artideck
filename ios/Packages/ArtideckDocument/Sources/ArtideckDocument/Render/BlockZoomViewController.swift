import ArtideckKit
import UIKit
import WebKit

final class BlockZoomViewController: UIViewController, WKNavigationDelegate {
  private let node: JSONValue
  private let page: BlockPage
  private var started = false
  private static let centered = """
    const style = document.createElement('style');
    style.textContent = 'html, body { height: 100%; margin: 0; } #root { min-height: 100%; display: flex; flex-direction: column; justify-content: center; }';
    document.head.appendChild(style);
    """

  init(node: JSONValue, page: BlockPage) {
    self.node = node
    self.page = page
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .fullScreen
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = page.dataStore
    configuration.ignoresViewportScaleLimits = true
    configuration.userContentController.addUserScript(WebBlockView.input(node, page: page))
    configuration.userContentController.addUserScript(WKUserScript(source: Self.centered, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    let web = WKWebView(frame: view.bounds, configuration: configuration)
    web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    web.isOpaque = false
    web.backgroundColor = .clear
    web.scrollView.backgroundColor = .clear
    web.navigationDelegate = self
    web.accessibilityIdentifier = "document.block.zoom"
    view.addSubview(web)
    var config = UIButton.Configuration.glass()
    config.image = UIImage(systemName: "xmark")
    config.cornerStyle = .capsule
    let close = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    close.accessibilityLabel = String(localized: "document.block.close", bundle: .module)
    close.accessibilityIdentifier = "document.block.zoom.close"
    close.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(close)
    NSLayoutConstraint.activate([
      close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
      close.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      close.widthAnchor.constraint(equalToConstant: 44),
      close.heightAnchor.constraint(equalToConstant: 44),
    ])
    web.load(URLRequest(url: page.url))
  }

  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
    defer { started = true }
    return started && action.navigationType == .linkActivated ? .cancel : .allow
  }
}
