import ArtideckKit
import Foundation
import UIKit

final class AlertBlockView: UIView, KeptBlockView {
  private static let inset: CGFloat = 14
  private static let titleHeight: CGFloat = 18
  private let bar = UIView()
  private let box = UIView()
  private let icon = UIImageView()
  private let title = KeptViews.label(lines: 1)
  private let body = KeptViews.label()

  override init(frame: CGRect) {
    super.init(frame: frame)
    box.layer.cornerRadius = 10
    box.layer.cornerCurve = .continuous
    box.clipsToBounds = true
    addSubview(box)
    [bar, icon, title, body].forEach(box.addSubview)
    icon.contentMode = .center
    title.font = .scaled(13, .semibold)
    title.adjustsFontForContentSizeCategory = true
  }

  required init?(coder: NSCoder) { nil }

  enum Kind: String {
    case note, tip, important, warning, caution

    var color: UIColor {
      switch self {
      case .note: UIColor(red: 0.04, green: 0.39, blue: 0.94, alpha: 1)
      case .tip: UIColor(red: 0.10, green: 0.50, blue: 0.22, alpha: 1)
      case .important: UIColor(red: 0.51, green: 0.31, blue: 0.87, alpha: 1)
      case .warning: UIColor(red: 0.60, green: 0.40, blue: 0.00, alpha: 1)
      case .caution: UIColor(red: 0.81, green: 0.13, blue: 0.18, alpha: 1)
      }
    }

    var symbol: String {
      switch self {
      case .note: "info.circle"
      case .tip: "lightbulb"
      case .important: "exclamationmark.bubble"
      case .warning: "exclamationmark.triangle"
      case .caution: "exclamationmark.octagon"
      }
    }

    var title: String {
      switch self {
      case .note: String(localized: "document.alert.note", bundle: .module)
      case .tip: String(localized: "document.alert.tip", bundle: .module)
      case .important: String(localized: "document.alert.important", bundle: .module)
      case .warning: String(localized: "document.alert.warning", bundle: .module)
      case .caution: String(localized: "document.alert.caution", bundle: .module)
      }
    }
  }

  private static func content(_ node: KeptSnapshot) -> NSAttributedString {
    RichText.state(node["content"])
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    let text = KeptViews.textHeight(content(node), width: width - inset * 2)
    return KeptViews.margin * 2 + 10 + titleHeight + 4 + text + 12
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    let kind = Kind(rawValue: node["alertType"]?.string ?? "") ?? .note
    box.backgroundColor = kind.color.withAlphaComponent(0.08)
    bar.backgroundColor = kind.color
    icon.image = UIImage(systemName: kind.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
    icon.tintColor = kind.color
    title.text = kind.title
    title.textColor = kind.color
    body.attributedText = Self.content(node)
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let inset = Self.inset
    box.frame = bounds.insetBy(dx: 0, dy: KeptViews.margin)
    bar.frame = CGRect(x: 0, y: 0, width: 3, height: box.bounds.height)
    icon.frame = CGRect(x: inset, y: 10, width: 16, height: Self.titleHeight)
    title.frame = CGRect(x: inset + 22, y: 10, width: box.bounds.width - inset * 2 - 22, height: Self.titleHeight)
    let textHeight = KeptViews.textHeight(body.attributedText ?? NSAttributedString(), width: box.bounds.width - inset * 2)
    body.frame = CGRect(x: inset, y: 10 + Self.titleHeight + 4, width: box.bounds.width - inset * 2, height: textHeight)
  }
}

final class PendingBlockView: UIView, KeptBlockView {
  private let border = CAShapeLayer()
  private let icon = KeptViews.symbol("hourglass", size: 12, color: DocumentPalette.textSecondary)
  private let title = KeptViews.label(lines: 1)
  private let body = KeptViews.label()

  override init(frame: CGRect) {
    super.init(frame: frame)
    border.fillColor = nil
    border.lineWidth = 1
    border.lineDashPattern = [4, 3]
    layer.addSublayer(border)
    [icon, title, body].forEach(addSubview)
    title.font = .scaled(13, .semibold)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = DocumentPalette.textSecondary
    title.text = String(localized: "document.pending", bundle: .module)
  }

  required init?(coder: NSCoder) { nil }

  private static func intent(_ node: KeptSnapshot) -> NSAttributedString {
    var style = TextStyle()
    style.color = DocumentPalette.textSecondary
    return RichText.inline([.object(["type": .string("text"), "text": node["intent"] ?? .string("")])], style: style)
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    KeptViews.margin * 2 + 12 + 18 + 4 + KeptViews.textHeight(intent(node), width: width - 28) + 12
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    body.attributedText = Self.intent(node)
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let box = bounds.insetBy(dx: 0.5, dy: KeptViews.margin)
    border.strokeColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    border.path = UIBezierPath(roundedRect: box, cornerRadius: 10).cgPath
    icon.frame = CGRect(x: 14, y: box.minY + 12, width: 16, height: 18)
    title.frame = CGRect(x: 36, y: box.minY + 12, width: box.width - 50, height: 18)
    body.frame = CGRect(x: 14, y: box.minY + 34, width: box.width - 28, height: KeptViews.textHeight(body.attributedText ?? NSAttributedString(), width: box.width - 28))
  }
}

final class FootnotesBlockView: UIView, KeptBlockView {
  private let rule = UIView()
  private let caption = KeptViews.label(lines: 1)
  private var rows: [(UILabel, UILabel)] = []

  override init(frame: CGRect) {
    super.init(frame: frame)
    rule.backgroundColor = .separator
    caption.font = .scaled(12, .semibold)
    caption.adjustsFontForContentSizeCategory = true
    caption.textColor = DocumentPalette.textTertiary
    caption.text = String(localized: "document.footnotes", bundle: .module)
    [rule, caption].forEach(addSubview)
  }

  required init?(coder: NSCoder) { nil }

  private static func entries(_ node: KeptSnapshot) -> [(String, NSAttributedString)] {
    guard case .object(let definitions) = node["definitions"] ?? .null else { return [] }
    var style = TextStyle()
    style.size = 14
    style.color = DocumentPalette.textSecondary
    return definitions.keys.sorted { (Int($0) ?? .max, $0) < (Int($1) ?? .max, $1) }.map { id in
      (id, RichText.inline([.object(["type": .string("text"), "text": definitions[id] ?? .string("")])], style: style))
    }
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    let rows = entries(node).reduce(CGFloat(0)) { $0 + KeptViews.textHeight($1.1, width: width - 28) + 6 }
    return KeptViews.margin * 2 + 14 + 16 + 8 + rows
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    rows.forEach { $0.0.removeFromSuperview(); $0.1.removeFromSuperview() }
    rows = Self.entries(node).map { id, text in
      let number = KeptViews.label(lines: 1)
      number.text = id
      number.font = .scaled(13, .medium, .digits)
      number.adjustsFontForContentSizeCategory = true
      number.textColor = DocumentPalette.accent
      let body = KeptViews.label()
      body.attributedText = text
      addSubview(number)
      addSubview(body)
      return (number, body)
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    rule.frame = CGRect(x: 0, y: KeptViews.margin, width: min(120, bounds.width), height: 1 / max(1, traitCollection.displayScale))
    caption.frame = CGRect(x: 0, y: KeptViews.margin + 14, width: bounds.width, height: 16)
    var y = KeptViews.margin + 14 + 16 + 8
    for (number, body) in rows {
      let height = KeptViews.textHeight(body.attributedText ?? NSAttributedString(), width: bounds.width - 28)
      number.frame = CGRect(x: 0, y: y + 1, width: 24, height: 17)
      body.frame = CGRect(x: 28, y: y, width: bounds.width - 28, height: height)
      y += height + 6
    }
  }
}
