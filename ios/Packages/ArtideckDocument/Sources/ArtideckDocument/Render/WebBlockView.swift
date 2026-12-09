import ArtideckKit
import Foundation
import Lexical
import UIKit
import WebKit

@MainActor
public struct BlockPage {
  public let url: URL
  public let artifactID: String
  public let contentBase: URL?
  public let dataStore: WKWebsiteDataStore

  public init(url: URL, artifactID: String, contentBase: URL?, dataStore: WKWebsiteDataStore) {
    self.url = url
    self.artifactID = artifactID
    self.contentBase = contentBase
    self.dataStore = dataStore
  }
}

final class WebBlockView: UIView, KeptBlockView, WKNavigationDelegate, WKUIDelegate {
  private static let handler = "artideckBlock"
  private var webView: WKWebView?
  private var loaded: JSONValue?
  private var key: NodeKey?
  private var settled = false
  private weak var state: BlockState?
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let expand = UIButton(configuration: .gray())
  private static let zoomable: Set<String> = ["mermaid", "chart"]

  override init(frame: CGRect) {
    super.init(frame: frame)
    spinner.hidesWhenStopped = true
    addSubview(spinner)
    expand.configuration?.image = UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
    expand.configuration?.cornerStyle = .capsule
    expand.accessibilityLabel = String(localized: "document.block.expand", bundle: .module)
    expand.accessibilityIdentifier = "document.block.expand"
    expand.isHidden = true
    expand.addAction(UIAction { [weak self] _ in self?.zoom() }, for: .primaryActionTriggered)
    addSubview(expand)
  }

  static func input(_ node: JSONValue, page: BlockPage) -> WKUserScript {
    let input: JSONValue = .object([
      "id": .string(page.artifactID),
      "contentBase": .string(page.contentBase?.absoluteString ?? ""),
      "node": node,
    ])
    let json = (try? input.data()).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    return WKUserScript(source: "window.__artideckBlock = \(json);", injectionTime: .atDocumentStart, forMainFrameOnly: true)
  }

  private func zoom() {
    guard let loaded, let page = state?.page,
      let host = sequence(first: next, next: { $0?.next }).lazy.compactMap({ $0 as? UIViewController }).first
    else { return }
    host.present(BlockZoomViewController(node: loaded, page: page), animated: true)
  }

  required init?(coder: NSCoder) { nil }

  static func estimate(_ node: KeptSnapshot) -> CGFloat {
    switch node.type {
    case "katex-block": 64
    case "chart": 300
    case "dynamic": CGFloat(node["initialHeight"]?.number ?? 240)
    case "ref": 320
    default: 220
    }
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    (state?.heights[node.key] ?? estimate(node)) + KeptViews.margin * 2
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    key = node.key
    self.state = state
    expand.isHidden = !Self.zoomable.contains(node.type)
    let source = node.json
    guard source != loaded, let page = state?.page else { return }
    loaded = source
    load(source, page: page)
  }

  private func load(_ node: JSONValue, page: BlockPage) {
    webView?.removeFromSuperview()
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = page.dataStore
    let controller = WKUserContentController()
    controller.addUserScript(Self.input(node, page: page))
    controller.add(WeakMessageHandler(self), name: Self.handler)
    configuration.userContentController = controller
    let view = WKWebView(frame: bounds.insetBy(dx: 0, dy: KeptViews.margin), configuration: configuration)
    view.isOpaque = false
    view.backgroundColor = .clear
    view.scrollView.backgroundColor = .clear
    view.scrollView.isScrollEnabled = false
    view.scrollView.bounces = false
    view.navigationDelegate = self
    view.uiDelegate = self
    insertSubview(view, belowSubview: spinner)
    bringSubviewToFront(expand)
    webView = view
    settled = false
    spinner.startAnimating()
    view.load(URLRequest(url: page.url))
  }

  fileprivate func received(_ body: Any) {
    guard let message = body as? [String: Any], let height = message["height"] as? Double, height > 0, let key else { return }
    spinner.stopAnimating()
    state?.setHeight(CGFloat(height), for: key)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    webView?.frame = bounds.insetBy(dx: 0, dy: KeptViews.margin)
    spinner.center = CGPoint(x: bounds.midX, y: bounds.midY)
    expand.frame = CGRect(x: bounds.width - 36, y: bounds.height - KeptViews.margin - 36, width: 32, height: 32)
  }

  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
    guard action.targetFrame?.isMainFrame ?? false, settled, let url = action.request.url, url.scheme != "about",
      !Self.samePage(url, state?.page?.url)
    else { return .allow }
    state?.openURL?(url)
    return .cancel
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    settled = true
  }

  private static func samePage(_ url: URL, _ page: URL?) -> Bool {
    guard let page, var a = URLComponents(url: url, resolvingAgainstBaseURL: false), var b = URLComponents(url: page, resolvingAgainstBaseURL: false) else { return false }
    a.fragment = nil
    b.fragment = nil
    return a.url == b.url
  }

  func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    if let url = action.request.url { state?.openURL?(url) }
    return nil
  }
}

private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
  private weak var target: WebBlockView?

  init(_ target: WebBlockView) {
    self.target = target
  }

  func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
    MainActor.assumeIsolated { target?.received(message.body) }
  }
}
