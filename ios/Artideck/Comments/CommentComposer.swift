import ArtideckKit
import UIKit

final class CommentComposer: UIView, UITextViewDelegate {
  private let target = UILabel()
  private let clear = UIButton(type: .system)
  private let field = UITextView()
  private let placeholder = UILabel()
  private let send = UIButton(type: .system)
  private var fieldHeight: NSLayoutConstraint!
  var onSend: ((String) -> Void)?
  var onClear: (() -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = Palette.background
    let line = UIView()
    line.backgroundColor = Palette.separator
    target.font = .scaled(13)
    target.adjustsFontForContentSizeCategory = true
    target.textColor = Palette.textSecondary
    target.lineBreakMode = .byTruncatingTail
    clear.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13)), for: .normal)
    clear.tintColor = Palette.textTertiary
    clear.addAction(UIAction { [weak self] _ in self?.onClear?() }, for: .primaryActionTriggered)
    target.setContentHuggingPriority(.defaultLow, for: .horizontal)
    target.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    clear.setContentHuggingPriority(.required, for: .horizontal)
    let head = UIStackView(arrangedSubviews: [target, clear])
    head.spacing = 6
    head.alignment = .center
    field.font = .scaled(15)
    field.adjustsFontForContentSizeCategory = true
    field.backgroundColor = Palette.surface
    field.layer.cornerRadius = 18
    field.layer.cornerCurve = .continuous
    field.textContainerInset = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
    field.delegate = self
    placeholder.font = .scaled(15)
    placeholder.adjustsFontForContentSizeCategory = true
    placeholder.textColor = Palette.textTertiary
    var config = UIButton.Configuration.filled()
    config.image = UIImage(systemName: "arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
    config.cornerStyle = .capsule
    config.baseBackgroundColor = Palette.accent
    send.configuration = config
    send.accessibilityLabel = String(localized: "comments.send")
    send.isEnabled = false
    send.addAction(UIAction { [weak self] _ in self?.submit() }, for: .primaryActionTriggered)
    for view in [line, head, field, placeholder, send] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      addSubview(view)
    }
    fieldHeight = field.heightAnchor.constraint(equalToConstant: 36)
    NSLayoutConstraint.activate([
      line.topAnchor.constraint(equalTo: topAnchor),
      line.leadingAnchor.constraint(equalTo: leadingAnchor),
      line.trailingAnchor.constraint(equalTo: trailingAnchor),
      line.heightAnchor.constraint(equalToConstant: 0.5),
      head.topAnchor.constraint(equalTo: topAnchor, constant: 8),
      head.heightAnchor.constraint(equalToConstant: 24),
      head.leadingAnchor.constraint(equalTo: field.leadingAnchor, constant: 15),
      head.trailingAnchor.constraint(equalTo: send.centerXAnchor, constant: 12),
      clear.widthAnchor.constraint(equalToConstant: 24),
      clear.heightAnchor.constraint(equalToConstant: 24),
      field.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 6),
      field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
      field.trailingAnchor.constraint(equalTo: send.leadingAnchor, constant: -8),
      field.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
      fieldHeight,
      placeholder.leadingAnchor.constraint(equalTo: field.leadingAnchor, constant: 15),
      placeholder.centerYAnchor.constraint(equalTo: field.topAnchor, constant: 18),
      send.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
      send.bottomAnchor.constraint(equalTo: field.bottomAnchor),
      send.widthAnchor.constraint(equalToConstant: 36),
      send.heightAnchor.constraint(equalToConstant: 36),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(target text: String?, placeholder hint: String, clearable: Bool) {
    target.text = text
    target.superview?.isHidden = text == nil
    clear.isHidden = !clearable
    placeholder.text = hint
  }

  var busy = false {
    didSet { send.isEnabled = !busy && !trimmed.isEmpty }
  }

  func reset() {
    field.text = ""
    textViewDidChange(field)
  }

  func focus() {
    field.becomeFirstResponder()
  }

  private var trimmed: String { field.text.trimmingCharacters(in: .whitespacesAndNewlines) }

  func textViewDidChange(_ textView: UITextView) {
    placeholder.isHidden = !textView.text.isEmpty
    send.isEnabled = !busy && !trimmed.isEmpty
    let fitting = textView.sizeThatFits(CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)).height
    fieldHeight.constant = min(max(36, fitting), 120)
    textView.isScrollEnabled = fitting > 120
  }

  private func submit() {
    guard !trimmed.isEmpty, !busy else { return }
    onSend?(trimmed)
  }
}
