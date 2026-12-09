import ArtideckKit
import Foundation
import Lexical
import SafariServices
import UIKit

extension NodeType {
  static let artideckOpaque = NodeType(rawValue: "artideck-opaque")
}

public final class OpaqueNode: DecoratorNode {
  public private(set) var original: JSONValue = .null
  public private(set) var isBlock = true

  public convenience init(original: JSONValue, isBlock: Bool, key: NodeKey? = nil) {
    self.init(key)
    self.original = original
    self.isBlock = isBlock
  }

  public required init(_ key: NodeKey?) {
    super.init(key)
  }

  public required init(from decoder: Decoder) throws {
    let fields = try NodeFields.decode(from: decoder)
    try super.init(from: decoder)
    original = fields["original"] ?? .null
    isBlock = fields["block"]?.bool ?? true
  }

  override public func encode(to encoder: Encoder) throws {
    try super.encode(to: encoder)
    try NodeFields.encode(["original": original, "block": .bool(isBlock)], to: encoder)
  }

  override public class func getType() -> NodeType { .artideckOpaque }

  override public func clone() -> Self {
    Self(original: original, isBlock: isBlock, key: key)
  }

  public var originalType: String { original["type"]?.string ?? "" }

  override public func createView() -> UIView {
    let block = isBlock
    return MainActor.assumeIsolated { block ? OpaqueBlockView() : UILabel() }
  }

  override public func decorate(view: UIView) {
    let name = BlockNames.name(for: originalType)
    let text = inlineLabel
    MainActor.assumeIsolated {
      if let block = view as? OpaqueBlockView {
        let state = getActiveEditor().flatMap(BlockState.of)
        block.show(name, page: state?.page)
        LockBadge.update(block, locked: state?.editing == true)
      } else if let label = view as? UILabel {
        label.text = text
        label.textColor = DocumentPalette.textSecondary
      }
    }
  }

  private var inlineLabel: String {
    BlockNames.inlineText(for: original) ?? "…"
  }

  override public func sizeForDecoratorView(textViewWidth: CGFloat, attributes: [NSAttributedString.Key: Any]) -> CGSize {
    if isBlock { return CGSize(width: textViewWidth, height: OpaqueBlockView.height) }
    let font = attributes[.font] as? UIFont ?? .preferredFont(forTextStyle: .body)
    let size = (inlineLabel as NSString).size(withAttributes: [.font: font])
    return CGSize(width: ceil(size.width), height: ceil(font.lineHeight))
  }
}

final class OpaqueBlockView: UIView {
  static let height: CGFloat = 60 + 8 * 2
  private let label = UILabel()
  private let icon = UIImageView(image: UIImage(systemName: "square.dashed"))
  private let open = UIButton(configuration: .plain())
  private let box = UIView()
  private var url: URL?

  override init(frame: CGRect) {
    super.init(frame: frame)
    box.backgroundColor = DocumentPalette.surface
    box.layer.cornerRadius = KeptViews.cardRadius
    box.layer.cornerCurve = .continuous
    box.translatesAutoresizingMaskIntoConstraints = false
    addSubview(box)
    icon.tintColor = DocumentPalette.textTertiary
    icon.setContentHuggingPriority(.required, for: .horizontal)
    label.font = .scaled(14)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = DocumentPalette.textSecondary
    label.numberOfLines = 2
    var button = UIButton.Configuration.plain()
    button.cornerStyle = .capsule
    button.background.backgroundColor = DocumentPalette.background
    button.background.strokeColor = .separator
    button.background.strokeWidth = 0.5
    button.baseForegroundColor = DocumentPalette.text
    button.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
    button.attributedTitle = AttributedString(String(localized: "document.block.openWeb", bundle: .module), attributes: AttributeContainer([.font: UIFont.scaled(13, .semibold)]))
    open.configuration = button
    open.accessibilityIdentifier = "document.block.openWeb"
    open.setContentHuggingPriority(.required, for: .horizontal)
    open.setContentCompressionResistancePriority(.required, for: .horizontal)
    open.addAction(UIAction { [weak self] _ in self?.openWeb() }, for: .primaryActionTriggered)
    let row = UIStackView(arrangedSubviews: [icon, label, open])
    row.spacing = 10
    row.alignment = .center
    row.setCustomSpacing(12, after: label)
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      box.leadingAnchor.constraint(equalTo: leadingAnchor),
      box.trailingAnchor.constraint(equalTo: trailingAnchor),
      box.topAnchor.constraint(equalTo: topAnchor, constant: KeptViews.margin),
      box.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -KeptViews.margin),
      row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
      row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
      row.centerYAnchor.constraint(equalTo: box.centerYAnchor),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ name: String, page: BlockPage? = nil) {
    label.text = String(localized: "document.block.webOnly \(name)", bundle: .module)
    url = page?.url.deletingLastPathComponent()
    open.isHidden = url == nil
  }

  private func openWeb() {
    guard let url,
      let host = sequence(first: next, next: { $0?.next }).lazy.compactMap({ $0 as? UIViewController }).first
    else { return }
    host.present(SFSafariViewController(url: url), animated: true)
  }
}

enum BlockNames {
  static func name(for type: String) -> String {
    switch type {
    case "table": String(localized: "document.block.table", bundle: .module)
    case "mermaid": String(localized: "document.block.diagram", bundle: .module)
    case "chart": String(localized: "document.block.chart", bundle: .module)
    case "katex-block": String(localized: "document.block.math", bundle: .module)
    case "excalidraw", "embed": String(localized: "document.block.drawing", bundle: .module)
    default: String(localized: "document.block.generic", bundle: .module)
    }
  }

  static func inlineText(for node: JSONValue) -> String? {
    if let equation = node["equation"]?.string { return equation }
    if let text = node["text"]?.string { return text }
    if let to = node["to"]?.string { return to.split(separator: "/").last.map(String.init) }
    return nil
  }
}
