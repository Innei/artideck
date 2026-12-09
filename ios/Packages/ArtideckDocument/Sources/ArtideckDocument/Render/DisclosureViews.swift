import ArtideckKit
import Foundation
import Lexical
import SwiftMath
import UIKit

final class DetailsBlockView: UIView, KeptBlockView {
  private static let inset: CGFloat = 14
  private let box = UIView()
  private let chevron = KeptViews.symbol("chevron.right", size: 11, color: DocumentPalette.textSecondary)
  private let summary = KeptViews.label()
  private let body = KeptViews.label()
  private var key: NodeKey?
  private var initiallyOpen = false
  private weak var state: BlockState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    box.backgroundColor = DocumentPalette.surface
    box.layer.cornerRadius = KeptViews.cardRadius
    box.layer.cornerCurve = .continuous
    addSubview(box)
    [chevron, summary, body].forEach(box.addSubview)
    box.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(toggle)))
    isAccessibilityElement = true
    accessibilityTraits = .button
  }

  required init?(coder: NSCoder) { nil }

  private static func summaryText(_ node: KeptSnapshot) -> NSAttributedString {
    var style = TextStyle()
    style.weight = .semibold
    return RichText.inline([.object(["type": .string("text"), "text": node["summary"] ?? .string("")])], style: style)
  }

  private static func headerHeight(_ node: KeptSnapshot, width: CGFloat) -> CGFloat {
    max(44, KeptViews.textHeight(summaryText(node), width: width - inset * 2 - 20) + 24)
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    var height = KeptViews.margin * 2 + headerHeight(node, width: width)
    if state?.isExpanded(node.key, initially: node["open"]?.bool ?? false) ?? (node["open"]?.bool ?? false) {
      height += KeptViews.textHeight(RichText.blocks(node["children"]?.array ?? []), width: width - inset * 2) + 14
    }
    return height
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    key = node.key
    initiallyOpen = node["open"]?.bool ?? false
    self.state = state
    summary.attributedText = Self.summaryText(node)
    body.attributedText = RichText.blocks(node["children"]?.array ?? [])
    accessibilityLabel = summary.text
    setNeedsLayout()
  }

  private var open: Bool {
    guard let key else { return initiallyOpen }
    return state?.isExpanded(key, initially: initiallyOpen) ?? initiallyOpen
  }

  @objc private func toggle() {
    guard let key else { return }
    state?.toggle(key, initially: initiallyOpen)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let inset = Self.inset
    box.frame = bounds.insetBy(dx: 0, dy: KeptViews.margin)
    let summaryHeight = KeptViews.textHeight(summary.attributedText ?? NSAttributedString(), width: box.bounds.width - inset * 2 - 20)
    let header = max(44, summaryHeight + 24)
    chevron.frame = CGRect(x: inset - 2, y: (header - 16) / 2, width: 16, height: 16)
    chevron.transform = open ? CGAffineTransform(rotationAngle: .pi / 2) : .identity
    summary.frame = CGRect(x: inset + 20, y: (header - summaryHeight) / 2, width: box.bounds.width - inset * 2 - 20, height: summaryHeight)
    body.isHidden = !open
    body.frame = CGRect(x: inset, y: header, width: box.bounds.width - inset * 2, height: KeptViews.textHeight(body.attributedText ?? NSAttributedString(), width: box.bounds.width - inset * 2))
    accessibilityValue = open ? String(localized: "document.details.expanded", bundle: .module) : String(localized: "document.details.collapsed", bundle: .module)
  }
}

final class StepsBlockView: UIView, KeptBlockView {
  private static let rail: CGFloat = 36
  private static let gap: CGFloat = 16
  private var parts: [(circle: UILabel, title: UILabel, body: UILabel, line: UIView)] = []

  private static func steps(_ node: KeptSnapshot) -> [(NSAttributedString, NSAttributedString)] {
    var heading = TextStyle()
    heading.weight = .semibold
    return (node["steps"]?.array ?? []).map { step in
      (RichText.inline([.object(["type": .string("text"), "text": step["title"] ?? .string("")])], style: heading), RichText.state(step["content"]))
    }
  }

  private static func stepHeight(_ step: (NSAttributedString, NSAttributedString), width: CGFloat) -> CGFloat {
    let title = max(24, KeptViews.textHeight(step.0, width: width - rail))
    let body = KeptViews.textHeight(step.1, width: width - rail)
    return title + (body > 0 ? 4 + body : 0)
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    let items = steps(node)
    let content = items.reduce(CGFloat(0)) { $0 + stepHeight($1, width: width) } + gap * CGFloat(max(0, items.count - 1))
    return KeptViews.margin * 2 + content
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    parts.forEach { $0.circle.removeFromSuperview(); $0.title.removeFromSuperview(); $0.body.removeFromSuperview(); $0.line.removeFromSuperview() }
    parts = Self.steps(node).enumerated().map { index, step in
      let circle = KeptViews.label(lines: 1)
      circle.text = "\(index + 1)"
      circle.textAlignment = .center
      circle.font = .scaled(12, .semibold, .digits)
      circle.adjustsFontForContentSizeCategory = true
      circle.textColor = DocumentPalette.text
      circle.backgroundColor = DocumentPalette.surface
      circle.layer.cornerRadius = 12
      circle.clipsToBounds = true
      let title = KeptViews.label()
      title.attributedText = step.0
      let body = KeptViews.label()
      body.attributedText = step.1
      let line = UIView()
      line.backgroundColor = UIColor.separator
      [line, circle, title, body].forEach(addSubview)
      return (circle, title, body, line)
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let width = bounds.width
    var y = KeptViews.margin
    for (index, part) in parts.enumerated() {
      let titleHeight = max(24, KeptViews.textHeight(part.title.attributedText ?? NSAttributedString(), width: width - Self.rail))
      let bodyHeight = KeptViews.textHeight(part.body.attributedText ?? NSAttributedString(), width: width - Self.rail)
      part.circle.frame = CGRect(x: 0, y: y, width: 24, height: 24)
      part.title.frame = CGRect(x: Self.rail, y: y, width: width - Self.rail, height: titleHeight)
      part.body.frame = CGRect(x: Self.rail, y: y + titleHeight + 4, width: width - Self.rail, height: bodyHeight)
      let height = titleHeight + (bodyHeight > 0 ? 4 + bodyHeight : 0)
      let last = index == parts.count - 1
      part.line.isHidden = last
      part.line.frame = CGRect(x: 11.25, y: y + 28, width: 1.5, height: max(0, height + Self.gap - 32))
      y += height + Self.gap
    }
  }
}

final class InlineChipView: UIView {
  private static let pad: CGFloat = 5
  private let icon = UIImageView()
  private let label = KeptViews.label(lines: 1)
  private var formula: MTMathUILabel?
  private var askButton: AskButton?
  private var url: URL?
  private var raised = false
  private weak var state: BlockState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    layer.cornerRadius = 5
    layer.cornerCurve = .continuous
    icon.contentMode = .center
    addSubview(icon)
    addSubview(label)
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(open)))
  }

  required init?(coder: NSCoder) { nil }

  private struct Look {
    var text: String
    var symbol: String?
    var color: UIColor
    var fill: UIColor
    var monospaced = false
    var scale: CGFloat = 1
    var badge: String?
    var raised = false
    var iconColor: UIColor?
  }

  private static func look(_ node: KeptSnapshot, state: BlockState?) -> Look {
    let json = JSONValue.object(node.fields.merging(["type": .string(node.type)]) { a, _ in a })
    if node.type == "ask", let id = node["askId"]?.string, let tag = state?.asks[id] {
      return Look(text: tag.text, symbol: tag.symbol, color: tag.color, fill: tag.fill, badge: tag.badge)
    }
    switch node.type {
    case "ref":
      let info = node["to"]?.string.flatMap { state?.refs[$0] }
      var look = Look(text: InlineLabels.ref(json, title: info?.title), symbol: InlineLabels.refSymbol(json), color: DocumentPalette.accent, fill: .clear)
      if let verify = info?.verify {
        look.symbol = InlineLabels.verifySymbol(verify)
        look.iconColor = InlineLabels.verifyColor(verify)
      }
      return look
    case "ask": return Look(text: InlineLabels.ask(json), symbol: "questionmark.circle", color: DocumentPalette.textSecondary, fill: DocumentPalette.fill)
    case "footnote": return Look(text: node["identifier"]?.string ?? "", color: DocumentPalette.accent, fill: .clear, scale: 0.7, raised: true)
    case "katex-inline": return Look(text: node["equation"]?.string ?? "", color: DocumentPalette.text, fill: DocumentPalette.fill, monospaced: true, scale: 0.9)
    default: return Look(text: node["text"]?.string ?? "…", color: DocumentPalette.textSecondary, fill: .clear)
    }
  }

  private static func symbol(_ name: String?, base: UIFont) -> UIImage? {
    name.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: base.pointSize * 0.7, weight: .semibold)) }
  }

  private static func iconSide(_ image: UIImage, font: UIFont) -> CGFloat {
    max(font.pointSize + 3, ceil(image.size.width) + 5)
  }

  private static func font(_ look: Look, base: UIFont) -> UIFont {
    let size = base.pointSize * look.scale
    return look.monospaced ? .scaled(size, .regular, .monospaced) : .scaled(size, .medium)
  }

  private static func title(_ look: Look, font: UIFont) -> NSAttributedString {
    let out = NSMutableAttributedString()
    if let badge = look.badge {
      out.append(NSAttributedString(string: badge + " ", attributes: [.font: UIFont.scaled(font.pointSize * 0.8, .semibold), .foregroundColor: DocumentPalette.accent]))
    }
    out.append(NSAttributedString(string: look.text, attributes: [.font: font, .foregroundColor: look.color]))
    return out
  }

  private static func typeset(_ node: KeptSnapshot, base: UIFont) -> MTMathUILabel? {
    guard node.type == "katex-inline", let equation = node["equation"]?.string, !equation.isEmpty else { return nil }
    let formula = MTMathUILabel()
    formula.labelMode = .text
    formula.fontSize = base.pointSize * 1.05
    formula.textColor = DocumentPalette.text
    formula.displayErrorInline = false
    formula.latex = equation
    return formula.error == nil ? formula : nil
  }

  static func size(_ node: KeptSnapshot, font base: UIFont, state: BlockState? = nil) -> CGSize {
    if let formula = typeset(node, base: base) {
      let size = formula.intrinsicContentSize
      return CGSize(width: ceil(size.width + 2), height: ceil(max(base.lineHeight, size.height)))
    }
    let look = look(node, state: state)
    let font = font(look, base: base)
    let text = title(look, font: font).size().width
    let iconWidth = symbol(look.symbol, base: base).map { iconSide($0, font: font) } ?? 0
    let pad = look.fill == .clear ? 1 : Self.pad
    return CGSize(width: ceil(text + iconWidth + pad * 2), height: ceil(base.lineHeight))
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    let look = Self.look(node, state: state)
    raised = look.raised
    self.state = state
    let base = UIFont.scaled(17)
    label.font = Self.font(look, base: base)
    label.attributedText = Self.title(look, font: label.font)
    backgroundColor = look.fill
    icon.image = Self.symbol(look.symbol, base: base)
    icon.tintColor = look.iconColor ?? look.color
    icon.isHidden = look.symbol == nil
    formula?.removeFromSuperview()
    formula = Self.typeset(node, base: base)
    if let formula {
      backgroundColor = .clear
      label.isHidden = true
      addSubview(formula)
    } else {
      label.isHidden = false
    }
    url = node.type == "ref" ? InlineLabels.refURL(JSONValue.object(node.fields)) : nil
    if node.type == "ask", let id = node["askId"]?.string, let presenter = state?.askPresenter {
      let button = askButton ?? AskButton()
      if askButton == nil {
        addSubview(button)
        askButton = button
      }
      button.arm(id, presenter: presenter)
      button.accessibilityLabel = [look.badge, look.text].compactMap { $0 }.joined(separator: " ")
      button.accessibilityIdentifier = "ask.\(id)"
    } else {
      askButton?.removeFromSuperview()
      askButton = nil
    }
    isUserInteractionEnabled = url != nil || askButton != nil
    accessibilityLabel = [look.badge, look.text].compactMap { $0 }.joined(separator: " ")
    accessibilityTraits = url != nil ? .link : .staticText
    isAccessibilityElement = askButton == nil
    setNeedsLayout()
  }

  @objc private func open() {
    guard let url else { return }
    state?.openURL?(url)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    if let formula {
      formula.frame = bounds.insetBy(dx: 1, dy: 0)
      return
    }
    let pad = backgroundColor == .clear ? 1 : Self.pad
    var x = pad
    if !icon.isHidden {
      let side = icon.image.map { Self.iconSide($0, font: label.font) } ?? label.font.pointSize + 3
      icon.frame = CGRect(x: x, y: 0, width: side, height: bounds.height)
      x += side
    }
    label.frame = CGRect(x: x, y: 0, width: bounds.width - x - pad, height: raised ? bounds.height * 0.6 : bounds.height)
    askButton?.frame = bounds
  }
}
