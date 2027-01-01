import ArtideckKit
import UIKit

/// The panel over the keyboard that takes a reject's reason (required: the agent fixes from it, and the hub
/// refuses an empty one) or a waiver's (optional: the hub writes "Waived").
final class VerifyComposer: UIViewController, UITextViewDelegate, UIGestureRecognizerDelegate {
  enum Kind { case reject, waive }

  private let kind: Kind
  private let quote: String
  private let send: (String) async -> Bool
  private let panel = UIView()
  private let field = UITextView()
  private let placeholder = UILabel()
  private lazy var sendButton = UIButton(configuration: sendConfiguration(), primaryAction: UIAction { [weak self] _ in self?.submit() })
  private var busy = false {
    didSet { update() }
  }

  init(kind: Kind, quote: String, send: @escaping (String) async -> Bool) {
    self.kind = kind
    self.quote = quote
    self.send = send
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .overFullScreen
    modalTransitionStyle = .crossDissolve
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = UIColor.black.withAlphaComponent(0.22)
    let dismissTap = UITapGestureRecognizer(target: self, action: #selector(cancel))
    dismissTap.delegate = self
    view.addGestureRecognizer(dismissTap)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
      self.field.layer.borderColor = Palette.accent.cgColor
    }
    panel.backgroundColor = Palette.background
    panel.layer.cornerRadius = 28
    panel.layer.cornerCurve = .continuous
    panel.accessibilityIdentifier = "verify.composer"
    let grabber = UIView()
    grabber.backgroundColor = Palette.separator
    grabber.layer.cornerRadius = 2.5
    var cancelConfig = UIButton.Configuration.plain()
    cancelConfig.title = String(localized: "verify.composer.cancel")
    cancelConfig.baseForegroundColor = Palette.accent
    cancelConfig.contentInsets = .zero
    cancelConfig.titleTextAttributesTransformer = Self.font(17, .regular)
    let cancelButton = UIButton(configuration: cancelConfig, primaryAction: UIAction { [weak self] _ in self?.cancel() })
    cancelButton.accessibilityIdentifier = "verify.composer.cancel"
    let title = VerifyText.label(String(localized: kind == .reject ? "verify.composer.reject.title" : "verify.composer.waive.title"), size: 17, weight: .semibold, color: Palette.text)
    title.textAlignment = .center
    sendButton.accessibilityIdentifier = "verify.composer.send"
    let bar = UIView()
    for item in [cancelButton, title, sendButton] as [UIView] {
      item.translatesAutoresizingMaskIntoConstraints = false
      bar.addSubview(item)
    }
    let mark = UIView()
    mark.backgroundColor = Palette.accent.withAlphaComponent(0.45)
    mark.widthAnchor.constraint(equalToConstant: 3).isActive = true
    let quoted = VerifyText.label(quote, size: 15, color: Palette.textSecondary)
    quoted.numberOfLines = 1
    quoted.lineBreakMode = .byTruncatingTail
    let quoteRow = UIStackView(arrangedSubviews: [mark, quoted])
    quoteRow.spacing = 10
    field.font = .scaled(16)
    field.adjustsFontForContentSizeCategory = true
    field.textColor = Palette.text
    field.backgroundColor = Palette.background
    field.layer.cornerRadius = 14
    field.layer.cornerCurve = .continuous
    field.layer.borderWidth = 1.5
    field.layer.borderColor = Palette.accent.cgColor
    field.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
    field.delegate = self
    field.accessibilityIdentifier = "verify.composer.field"
    placeholder.text = String(localized: kind == .reject ? "verify.composer.reject.placeholder" : "verify.composer.waive.placeholder")
    placeholder.font = .scaled(16)
    placeholder.adjustsFontForContentSizeCategory = true
    placeholder.textColor = Palette.textTertiary
    let hint = VerifyText.label(String(localized: kind == .reject ? "verify.composer.reject.hint" : "verify.composer.waive.hint"), size: 13, color: Palette.textTertiary)
    let column = UIStackView(arrangedSubviews: [bar, quoteRow, field, hint])
    column.axis = .vertical
    column.spacing = 14
    column.setCustomSpacing(10, after: field)
    for item in [panel, grabber, column, placeholder] as [UIView] { item.translatesAutoresizingMaskIntoConstraints = false }
    view.addSubview(panel)
    panel.addSubview(grabber)
    panel.addSubview(column)
    panel.addSubview(placeholder)
    view.keyboardLayoutGuide.followsUndockedKeyboard = true
    NSLayoutConstraint.activate([
      panel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
      panel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
      panel.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -1),
      grabber.topAnchor.constraint(equalTo: panel.topAnchor, constant: 7),
      grabber.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
      grabber.widthAnchor.constraint(equalToConstant: 36),
      grabber.heightAnchor.constraint(equalToConstant: 5),
      column.topAnchor.constraint(equalTo: panel.topAnchor, constant: 22),
      column.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),
      column.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
      column.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -20),
      bar.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),
      cancelButton.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
      cancelButton.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
      title.centerXAnchor.constraint(equalTo: bar.centerXAnchor),
      title.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
      title.leadingAnchor.constraint(greaterThanOrEqualTo: cancelButton.trailingAnchor, constant: 8),
      sendButton.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
      sendButton.topAnchor.constraint(equalTo: bar.topAnchor),
      sendButton.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
      field.heightAnchor.constraint(equalToConstant: 84),
      placeholder.leadingAnchor.constraint(equalTo: field.leadingAnchor, constant: 17),
      placeholder.topAnchor.constraint(equalTo: field.topAnchor, constant: 12),
    ])
    update()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    field.becomeFirstResponder()
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    !panel.frame.contains(touch.location(in: view))
  }

  func textViewDidChange(_ textView: UITextView) {
    update()
  }

  private var text: String { field.text.trimmingCharacters(in: .whitespacesAndNewlines) }

  private func update() {
    placeholder.isHidden = !field.text.isEmpty
    sendButton.isEnabled = !busy && (kind == .waive || !text.isEmpty)
    field.isEditable = !busy
  }

  private func sendConfiguration() -> UIButton.Configuration {
    var config = UIButton.Configuration.filled()
    config.title = String(localized: "verify.composer.send")
    config.cornerStyle = .capsule
    config.baseBackgroundColor = kind == .reject ? .systemRed : Palette.text
    config.baseForegroundColor = kind == .reject ? .white : Palette.background
    config.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16)
    config.titleTextAttributesTransformer = Self.font(16, .semibold)
    return config
  }

  private static func font(_ size: CGFloat, _ weight: UIFont.Weight) -> UIConfigurationTextAttributesTransformer {
    UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(size, weight)
      return next
    }
  }

  @objc private func cancel() {
    guard !busy else { return }
    field.resignFirstResponder()
    dismiss(animated: true)
  }

  private func submit() {
    guard !busy, kind == .waive || !text.isEmpty else { return }
    busy = true
    let text = text
    Task {
      let sent = await send(text)
      busy = false
      if sent {
        field.resignFirstResponder()
        dismiss(animated: true)
      } else {
        let alert = UIAlertController(title: String(localized: "artboard.sendFailed"), message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
      }
    }
  }
}
