import ArtideckKit
import UIKit
import WebKit

private final class WeakPageMessages: NSObject, WKScriptMessageHandler {
  weak var target: DocumentWebView?

  func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
    // Only the page itself: a dynamic block's iframe runs a document author's script and must not reach the app.
    let origin = message.frameInfo.securityOrigin
    guard DocumentAsset.isPageFrame(scheme: origin.protocol, host: origin.host, isMainFrame: message.frameInfo.isMainFrame) else { return }
    target?.received(message.body)
  }
}

/// The web document viewer built into the app, and the bridge to it. Messages wait until the page says
/// it is ready; after the web process dies the page reloads and gets the last document again.
final class DocumentWebView: UIView, WKNavigationDelegate, WKUIDelegate {
  var onMessage: ((PageMessage) -> Void)?
  let webView: WKWebView
  private let scheme = DocumentHostScheme()
  private let messages = WeakPageMessages()
  private var ready = false
  private var waiting: [NativeMessage] = []
  private var lastLoad: HostView?

  override init(frame: CGRect) {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.setURLSchemeHandler(scheme, forURLScheme: DocumentAsset.scheme)
    configuration.userContentController.add(messages, name: "artideckDoc")
    webView = WKWebView(frame: .zero, configuration: configuration)
    super.init(frame: frame)
    messages.target = self
    #if DEBUG
      webView.isInspectable = true
    #endif
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.scrollView.backgroundColor = .clear
    webView.navigationDelegate = self
    webView.uiDelegate = self
    webView.frame = bounds
    webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    webView.accessibilityIdentifier = "document.web"
    addSubview(webView)
    webView.load(URLRequest(url: DocumentAsset.page))
    followTextSize()
    registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in self.followTextSize() }
  }

  required init?(coder: NSCoder) { nil }

  /// The page's text scales with the system text size, within the app's range, as the native screens do.
  /// Text size adjust reflows the text at the screen's width; page zoom would scale the layout past it.
  private func followTextSize() {
    let traits = UITraitCollection(preferredContentSizeCategory: TypeRange.clamp(traitCollection.preferredContentSizeCategory))
    let percent = Int((UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traits) / 17 * 100).rounded())
    let script = "document.documentElement.style.setProperty('-webkit-text-size-adjust', '\(percent)%', 'important')"
    let controller = webView.configuration.userContentController
    controller.removeAllUserScripts()
    controller.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    webView.evaluateJavaScript(script)
  }

  /// Shows a document: images come only from the hosts its content bases name.
  func load(_ view: HostView, contentHosts: Set<String>) {
    scheme.allowedHosts = contentHosts
    lastLoad = view
    waiting.removeAll { if case .load = $0 { true } else { false } }
    send(.load(view))
  }

  func send(_ message: NativeMessage) {
    guard ready else { return waiting.append(message) }
    guard let data = try? JSONEncoder().encode(message.json), let json = String(data: data, encoding: .utf8) else { return }
    webView.evaluateJavaScript("window.__artideckDoc && window.__artideckDoc.receive(\(json))")
  }

  fileprivate func received(_ body: Any) {
    guard JSONSerialization.isValidJSONObject(body), let data = try? JSONSerialization.data(withJSONObject: body),
      let value = try? JSONDecoder().decode(JSONValue.self, from: data), let message = PageMessage(value)
    else { return }
    if message == .ready {
      ready = true
      let queued = waiting
      waiting = []
      queued.forEach(send)
    }
    onMessage?(message)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    ready = false
    waiting = lastLoad.map { [.load($0)] } ?? []
    webView.load(URLRequest(url: DocumentAsset.page))
  }

  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
    guard let url = action.request.url else { return .cancel }
    if url.scheme == DocumentAsset.scheme || url.scheme == "about" || action.targetFrame?.isMainFrame == false { return .allow }
    onMessage?(.openURL(url))
    return .cancel
  }

  func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    if let url = action.request.url { onMessage?(.openURL(url)) }
    return nil
  }
}
