import ArtideckKit
import UIKit

final class MarkComposer: UIView, UITextViewDelegate {
  var onSend: ((String) -> Void)?
  private let glass = UIVisualEffectView(effect: UIGlassEffect())
  private let thumb = UIImageView()
  private let field = UITextView()
  private let placeholder = UILabel()
  private let send = UIButton(type: .system)
  private var fieldHeight: NSLayoutConstraint!
  private let line = CGFloat(22).scaled(withText: 16)
  private var minField: CGFloat { max(36, line + 14) }

  override init(frame: CGRect) {
    super.init(frame: frame)
    maximumContentSizeCategory = TypeRange.chrome
    glass.layer.cornerRadius = 24
    glass.layer.cornerCurve = .continuous
    glass.clipsToBounds = true
    thumb.contentMode = .scaleAspectFill
    thumb.clipsToBounds = true
    thumb.layer.cornerRadius = 8
    thumb.layer.cornerCurve = .continuous
    thumb.layer.borderWidth = 0.5
    thumb.layer.borderColor = Palette.separator.cgColor
    thumb.backgroundColor = Palette.surface
    let style = NSMutableParagraphStyle()
    style.minimumLineHeight = line
    style.maximumLineHeight = line
    field.typingAttributes = [.font: UIFont.scaled(16), .paragraphStyle: style, .foregroundColor: Palette.text]
    field.backgroundColor = .clear
    field.textContainerInset = UIEdgeInsets(top: 7, left: 0, bottom: 7, right: 0)
    field.textContainer.lineFragmentPadding = 0
    field.delegate = self
    field.accessibilityIdentifier = "artboard.mark.field"
    placeholder.font = .scaled(16)
    placeholder.adjustsFontForContentSizeCategory = true
    placeholder.textColor = Palette.textTertiary
    var config = UIButton.Configuration.filled()
    config.image = UIImage(systemName: "arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold))
    config.cornerStyle = .capsule
    config.baseBackgroundColor = Palette.accent
    config.baseForegroundColor = .white
    send.configuration = config
    send.accessibilityLabel = String(localized: "comments.send")
    send.accessibilityIdentifier = "artboard.mark.send"
    send.isEnabled = false
    send.addAction(UIAction { [weak self] _ in self?.submit() }, for: .primaryActionTriggered)
    for view in [glass, thumb, field, placeholder, send] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
    }
    addSubview(glass)
    for view in [thumb, field, placeholder, send] as [UIView] { glass.contentView.addSubview(view) }
    fieldHeight = field.heightAnchor.constraint(equalToConstant: minField)
    let content = glass.contentView
    NSLayoutConstraint.activate([
      glass.topAnchor.constraint(equalTo: topAnchor),
      glass.bottomAnchor.constraint(equalTo: bottomAnchor),
      glass.leadingAnchor.constraint(equalTo: leadingAnchor),
      glass.trailingAnchor.constraint(equalTo: trailingAnchor),
      thumb.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
      thumb.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
      thumb.widthAnchor.constraint(equalToConstant: 52),
      thumb.heightAnchor.constraint(equalToConstant: 36),
      field.leadingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: 10),
      field.trailingAnchor.constraint(equalTo: send.leadingAnchor, constant: -10),
      field.topAnchor.constraint(equalTo: content.topAnchor, constant: 10),
      field.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
      fieldHeight,
      placeholder.leadingAnchor.constraint(equalTo: field.leadingAnchor),
      placeholder.trailingAnchor.constraint(lessThanOrEqualTo: field.trailingAnchor),
      placeholder.centerYAnchor.constraint(equalTo: field.topAnchor, constant: minField / 2),
      send.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -10),
      send.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
      send.widthAnchor.constraint(equalToConstant: 36),
      send.heightAnchor.constraint(equalToConstant: 36),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(preview: UIImage?, placeholder hint: String) {
    thumb.image = preview
    placeholder.text = hint
  }

  var busy = false {
    didSet { send.isEnabled = !busy && !trimmed.isEmpty }
  }

  func focus() {
    field.becomeFirstResponder()
  }

  private var trimmed: String { field.text.trimmingCharacters(in: .whitespacesAndNewlines) }

  func textViewDidChange(_ textView: UITextView) {
    placeholder.isHidden = !textView.text.isEmpty
    send.isEnabled = !busy && !trimmed.isEmpty
    let fitting = textView.sizeThatFits(CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)).height
    fieldHeight.constant = min(max(minField, fitting), 120)
    textView.isScrollEnabled = fitting > 120
  }

  private func submit() {
    guard !trimmed.isEmpty, !busy else { return }
    onSend?(trimmed)
  }
}
