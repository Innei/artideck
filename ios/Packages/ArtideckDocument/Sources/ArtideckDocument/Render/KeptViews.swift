import ArtideckKit
import Foundation
import UIKit

@MainActor
protocol KeptBlockView: UIView {
  init()
  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat
  func show(_ node: KeptSnapshot, state: BlockState?)
}

@MainActor
enum KeptViews {
  static let margin: CGFloat = 8
  static let cardRadius: CGFloat = 14

  static func blockView(for type: String) -> KeptBlockView.Type? {
    switch type {
    case "table": TableBlockView.self
    case "alert-quote": AlertBlockView.self
    case "details": DetailsBlockView.self
    case "steps": StepsBlockView.self
    case "footnote-section": FootnotesBlockView.self
    case "pending": PendingBlockView.self
    case "mermaid", "katex-block", "chart", "dynamic", "ref": WebBlockView.self
    default: nil
    }
  }

  static func make(_ node: KeptSnapshot) -> UIView {
    guard node.block else { return InlineChipView() }
    return blockView(for: node.type)?.init() ?? OpaqueBlockView()
  }

  static func decorate(_ view: UIView, _ node: KeptSnapshot, state: BlockState?) {
    if let block = view as? KeptBlockView {
      block.show(node, state: state)
    } else if let chip = view as? InlineChipView {
      chip.show(node, state: state)
    } else if let opaque = view as? OpaqueBlockView {
      opaque.show(BlockNames.name(for: node.type), page: state?.page)
    }
    if node.block { LockBadge.update(view, locked: state?.editing == true) }
  }

  static func size(_ node: KeptSnapshot, width: CGFloat, font: UIFont, state: BlockState?) -> CGSize {
    guard node.block else {
      let chip = InlineChipView.size(node, font: font, state: state)
      return CGSize(width: min(chip.width, floor(width)), height: chip.height)
    }
    guard let type = blockView(for: node.type) else { return CGSize(width: width, height: OpaqueBlockView.height) }
    return CGSize(width: width, height: ceil(type.height(node, width: width, state: state)))
  }

  static func textHeight(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
    guard text.length > 0, width > 0 else { return 0 }
    return ceil(text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
  }

  static func label(lines: Int = 0) -> UILabel {
    let label = UILabel()
    label.numberOfLines = lines
    return label
  }

  static func symbol(_ name: String, size: CGFloat, color: UIColor) -> UIImageView {
    let view = UIImageView(image: UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .semibold)))
    view.tintColor = color
    view.contentMode = .center
    return view
  }
}
