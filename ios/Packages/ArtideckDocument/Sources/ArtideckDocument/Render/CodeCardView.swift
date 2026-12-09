import HaklexNodes
import UIKit

final class CodeCardView: UIView, CodeBlockPresenting {
  private static let inset: CGFloat = 14
  private static let header: CGFloat = 36
  private let box = UIView()
  private let language = KeptViews.label(lines: 1)
  private let copy = UIButton(configuration: .plain())
  private let body = KeptViews.label()
  private var code = ""

  override init(frame: CGRect) {
    super.init(frame: frame)
    box.backgroundColor = DocumentPalette.surface
    box.layer.cornerRadius = KeptViews.cardRadius
    box.layer.cornerCurve = .continuous
    addSubview(box)
    language.font = .scaled(12, .semibold)
    language.adjustsFontForContentSizeCategory = true
    language.textColor = DocumentPalette.textSecondary
    var config = UIButton.Configuration.plain()
    config.image = UIImage(systemName: "doc.on.doc", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium))
    config.imagePadding = 4
    config.baseForegroundColor = DocumentPalette.textSecondary
    config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
    config.attributedTitle = AttributedString(
      String(localized: "document.code.copy", bundle: .module),
      attributes: AttributeContainer([.font: UIFont.scaled(12, .medium)]))
    copy.configuration = config
    copy.accessibilityIdentifier = "document.code.copy"
    copy.addAction(UIAction { [weak self] _ in self?.copyCode() }, for: .primaryActionTriggered)
    [language, copy, body].forEach(box.addSubview)
  }

  required init?(coder: NSCoder) { nil }

  static func lines(_ code: String) -> NSAttributedString {
    var rows = code.components(separatedBy: "\n")
    if rows.count > 1, rows.last?.isEmpty == true { rows.removeLast() }
    let font = UIFont.scaled(13, .regular, .monospaced)
    let digits = String(rows.count).count
    let digitWidth = ("0" as NSString).size(withAttributes: [.font: font]).width
    let gap: CGFloat = 12
    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = ceil(font.lineHeight * 1.45)
    paragraph.headIndent = digitWidth * CGFloat(digits) + gap
    var number: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: DocumentPalette.textTertiary, .paragraphStyle: paragraph]
    number[.kern] = gap
    let text: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: DocumentPalette.text, .paragraphStyle: paragraph]
    let out = NSMutableAttributedString()
    for (index, row) in rows.enumerated() {
      let label = String(index + 1)
      out.append(NSAttributedString(string: String(repeating: " ", count: digits - label.count) + label, attributes: number))
      out.append(NSAttributedString(string: index < rows.count - 1 ? row + "\n" : row, attributes: text))
    }
    return out
  }

  static func height(code: String, language: String, width: CGFloat) -> CGFloat {
    KeptViews.margin * 2 + header + KeptViews.textHeight(lines(code), width: width - inset * 2) + inset
  }

  func show(code: String, language: String) {
    self.code = code
    self.language.text = language.isEmpty ? nil : language.prefix(1).uppercased() + language.dropFirst()
    body.attributedText = Self.lines(code)
    body.accessibilityLabel = code
    setNeedsLayout()
  }

  private func copyCode() {
    UIPasteboard.general.string = code
    UINotificationFeedbackGenerator().notificationOccurred(.success)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let inset = Self.inset
    box.frame = bounds.insetBy(dx: 0, dy: KeptViews.margin)
    let copySize = copy.sizeThatFits(CGSize(width: 200, height: Self.header))
    copy.frame = CGRect(x: box.bounds.width - copySize.width - 6, y: (Self.header - copySize.height) / 2 + 2, width: copySize.width, height: copySize.height)
    language.frame = CGRect(x: inset, y: 2, width: copy.frame.minX - inset, height: Self.header)
    let textWidth = box.bounds.width - inset * 2
    body.frame = CGRect(x: inset, y: Self.header, width: textWidth, height: KeptViews.textHeight(body.attributedText ?? NSAttributedString(), width: textWidth))
  }
}
