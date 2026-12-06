import ArtideckKit
import Foundation
import Lexical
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
        block.show(name)
        LockBadge.update(block, locked: getActiveEditor().flatMap(BlockState.of)?.editing == true)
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
    if isBlock { return CGSize(width: textViewWidth, height: 56) }
    let font = attributes[.font] as? UIFont ?? .preferredFont(forTextStyle: .body)
    let size = (inlineLabel as NSString).size(withAttributes: [.font: font])
    return CGSize(width: ceil(size.width), height: ceil(font.lineHeight))
  }
}

final class OpaqueBlockView: UIView {
  private let label = UILabel()
  private let icon = UIImageView(image: UIImage(systemName: "square.dashed"))

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = DocumentPalette.surface
    layer.cornerRadius = 12
    layer.cornerCurve = .continuous
    icon.tintColor = DocumentPalette.textTertiary
    label.font = .scaled(14)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = DocumentPalette.textSecondary
    let row = UIStackView(arrangedSubviews: [icon, label])
    row.spacing = 8
    row.alignment = .center
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
      row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
      row.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ name: String) {
    label.text = String(localized: "document.block.webOnly \(name)", bundle: .module)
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
