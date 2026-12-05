import ArtideckKit
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
  private let message = UILabel()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    message.font = .systemFont(ofSize: 16)
    message.textColor = .secondaryLabel
    message.textAlignment = .center
    message.numberOfLines = 0
    message.text = String(localized: "share.notALink")
    message.isHidden = true
    var close = UIButton.Configuration.plain()
    close.title = String(localized: "share.close")
    let button = UIButton(configuration: close, primaryAction: UIAction { [weak self] _ in self?.finish() })
    let stack = UIStackView(arrangedSubviews: [message, button])
    stack.axis = .vertical
    stack.spacing = 16
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
    Task { await route() }
  }

  private func route() async {
    let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
    for provider in providers {
      if let link = await Self.link(in: provider), let url = URL(string: "artideck://a/\(link.id)\(link.key.map { "?key=\($0.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0)" } ?? "")") {
        if openContainingApp(url) {
          finish()
          return
        }
      }
    }
    message.isHidden = false
  }

  private static func link(in provider: NSItemProvider) async -> ArtifactLink? {
    for type in [UTType.url, UTType.plainText] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
      let item = try? await provider.loadItem(forTypeIdentifier: type.identifier)
      if let url = item as? URL, let link = ArtifactLink(url: url) { return link }
      if let text = item as? String, let link = ArtifactLink(text: text) { return link }
    }
    return nil
  }

  // Share extensions have no API to open their app; the hosting UIApplication is reached through the responder chain.
  private func openContainingApp(_ url: URL) -> Bool {
    let selector = NSSelectorFromString("openURL:options:completionHandler:")
    var responder: UIResponder? = self
    while let current = responder {
      if let application = NSClassFromString("UIApplication"), current.isKind(of: application), current.responds(to: selector) {
        typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
        unsafeBitCast(current.method(for: selector), to: Open.self)(current, selector, url as NSURL, NSDictionary(), nil)
        return true
      }
      responder = current.next
    }
    return false
  }

  private func finish() {
    extensionContext?.completeRequest(returningItems: nil)
  }
}
