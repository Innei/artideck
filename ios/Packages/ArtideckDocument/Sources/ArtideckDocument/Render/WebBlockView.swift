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
  private let placeholder = UIView()
  private let failure = UILabel()
  private let retry = UIButton(configuration: .plain())
  private let card = UIView()
  private let footer = UIControl()
  private let divider = UIView()
  private let footerIcon = KeptViews.symbol("scribble.variable", size: 13, color: DocumentPalette.textSecondary)
  private let footerTitle = UILabel()
  private let chevron = KeptViews.symbol("chevron.right", size: 12, color: DocumentPalette.textTertiary)
  private var timeout: Task<Void, Never>?
  private var name = ""
  private var target: URL?
  private static let zoomable: Set<String> = ["mermaid", "chart"]
  private static let footerHeight: CGFloat = 44
  private static let embedStyle = "[data-whiteboard-embed]{margin:0!important;border:0!important;border-radius:0!important}"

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
    placeholder.backgroundColor = DocumentPalette.surface
    placeholder.layer.cornerRadius = KeptViews.cardRadius
    placeholder.layer.cornerCurve = .continuous
    failure.font = .scaled(14)
    failure.adjustsFontForContentSizeCategory = true
    failure.textColor = DocumentPalette.textSecondary
    failure.numberOfLines = 2
    var again = UIButton.Configuration.plain()
    again.cornerStyle = .capsule
    again.background.backgroundColor = DocumentPalette.background
    again.background.strokeColor = .separator
    again.background.strokeWidth = 0.5
    again.baseForegroundColor = DocumentPalette.text
    again.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
    again.attributedTitle = AttributedString(String(localized: "document.block.retry", bundle: .module), attributes: AttributeContainer([.font: UIFont.scaled(13, .semibold)]))
    retry.configuration = again
    retry.accessibilityIdentifier = "document.block.retry"
    retry.addAction(UIAction { [weak self] _ in self?.reload() }, for: .primaryActionTriggered)
    card.layer.cornerRadius = KeptViews.cardRadius
    card.layer.cornerCurve = .continuous
    card.layer.borderWidth = 0.5
    card.clipsToBounds = true
    card.isUserInteractionEnabled = false
    footerTitle.adjustsFontForContentSizeCategory = true
    footer.accessibilityIdentifier = "document.whiteboard.open"
    footer.addAction(UIAction { [weak self] _ in self?.openTarget() }, for: .primaryActionTriggered)
    divider.backgroundColor = .separator
    [divider, footerIcon, footerTitle, chevron].forEach(footer.addSubview)
    [placeholder, card, failure, retry, footer].forEach(addSubview)
    addSubview(spinner)
    addSubview(expand)
    showFailure(false)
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

  static func isWhiteboard(_ node: KeptSnapshot) -> Bool {
    node.type == "ref" && node["whiteboard"]?.string != nil
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    (state?.heights[node.key] ?? estimate(node)) + KeptViews.margin * 2 + (isWhiteboard(node) ? footerHeight : 0)
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    key = node.key
    self.state = state
    expand.isHidden = !Self.zoomable.contains(node.type)
    let whiteboard = Self.isWhiteboard(node)
    let slug = node["whiteboard"]?.string ?? ""
    name = whiteboard ? String(localized: "document.whiteboard.kind", bundle: .module) : BlockNames.name(for: node.type)
    card.isHidden = !whiteboard
    footer.isHidden = !whiteboard
    target = whiteboard ? InlineLabels.refURL(node.json) : nil
    if whiteboard {
      let title = node["to"]?.string.flatMap { state?.refs[$0]?.title } ?? slug
      let text = NSMutableAttributedString(string: title, attributes: [.font: UIFont.scaled(15, .medium), .foregroundColor: DocumentPalette.text])
      text.append(NSAttributedString(string: " · \(name)", attributes: [.font: UIFont.scaled(13), .foregroundColor: DocumentPalette.textTertiary]))
      footerTitle.attributedText = text
      footer.accessibilityLabel = title
    }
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
    controller.addUserScript(WKUserScript(source: "document.documentElement.appendChild(Object.assign(document.createElement('style'),{textContent:'\(Self.embedStyle)'}));", injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    controller.add(WeakMessageHandler(self), name: Self.handler)
    configuration.userContentController = controller
    let view = WKWebView(frame: .zero, configuration: configuration)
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
    showFailure(false)
    placeholder.isHidden = false
    spinner.startAnimating()
    view.load(URLRequest(url: page.url))
    timeout?.cancel()
    timeout = Task { [weak self] in
      try? await Task.sleep(for: .seconds(20))
      guard !Task.isCancelled, let self, self.spinner.isAnimating else { return }
      self.fail()
    }
  }

  private func reload() {
    guard let loaded, let page = state?.page else { return }
    load(loaded, page: page)
  }

  private func fail() {
    timeout?.cancel()
    spinner.stopAnimating()
    webView?.isHidden = true
    placeholder.isHidden = false
    showFailure(true)
  }

  private func showFailure(_ failed: Bool) {
    failure.isHidden = !failed
    retry.isHidden = !failed
    if failed { failure.text = String(localized: "document.block.failed \(name)", bundle: .module) }
    setNeedsLayout()
  }

  private func openTarget() {
    if let target { state?.openURL?(target) }
  }

  fileprivate func received(_ body: Any) {
    guard let message = body as? [String: Any], let height = message["height"] as? Double, height > 0, let key else { return }
    timeout?.cancel()
    spinner.stopAnimating()
    placeholder.isHidden = true
    showFailure(false)
    webView?.isHidden = false
    state?.setHeight(CGFloat(height), for: key)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let footerHeight = footer.isHidden ? 0 : Self.footerHeight
    // Decorators can lay out before TextKit assigns their size. insetBy returns
    // CGRect.null when the insets exceed that size, whose infinite origin then
    // becomes NaN in the label's frame below.
    let box = CGRect(x: bounds.minX, y: bounds.minY + KeptViews.margin,
      width: bounds.width, height: max(0, bounds.height - KeptViews.margin * 2))
    let content = CGRect(x: box.minX, y: box.minY, width: box.width, height: max(0, box.height - footerHeight))
    let webFrame = footer.isHidden ? content : CGRect(x: content.minX + 0.5, y: content.minY + 0.5,
      width: max(0, content.width - 1), height: max(0, content.height - 1))
    webView?.frame = webFrame
    webView?.layer.cornerRadius = footer.isHidden ? 0 : KeptViews.cardRadius
    webView?.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    webView?.clipsToBounds = !footer.isHidden
    placeholder.frame = webFrame
    placeholder.layer.cornerRadius = footer.isHidden ? KeptViews.cardRadius : 0
    card.frame = box
    card.layer.borderColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    footer.frame = CGRect(x: box.minX, y: box.maxY - footerHeight, width: box.width, height: footerHeight)
    divider.frame = CGRect(x: 0, y: 0, width: box.width, height: 1 / max(1, traitCollection.displayScale))
    footerIcon.frame = CGRect(x: 14, y: 0, width: 18, height: footerHeight)
    chevron.frame = CGRect(x: box.width - 30, y: 0, width: 16, height: footerHeight)
    footerTitle.frame = CGRect(x: 40, y: 0, width: max(0, box.width - 76), height: footerHeight)
    spinner.center = CGPoint(x: content.midX, y: content.midY)
    let size = retry.sizeThatFits(CGSize(width: 160, height: 40))
    retry.frame = CGRect(x: content.maxX - 14 - size.width, y: content.midY - size.height / 2, width: size.width, height: size.height)
    failure.frame = CGRect(x: content.minX + 14, y: content.minY, width: max(0, retry.frame.minX - content.minX - 26), height: content.height)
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

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    fail()
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    fail()
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    fail()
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
