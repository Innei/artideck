import ArtideckKit
import UIKit

final class AskSubmitBar: UIView {
  var onSubmit: (() -> Void)?
  var onWithdraw: (() -> Void)?
  var onDecide: ((String) -> Void)?
  var onJump: (() -> Void)?

  private let glass = UIVisualEffectView(effect: UIGlassEffect())
  private let caption = UILabel()
  private let secondary = UIButton(configuration: BarButton.pill(prominent: false, title: nil))
  private let primary = UIButton(configuration: BarButton.pill(prominent: true, title: nil))
  private var state: AskBarState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    maximumContentSizeCategory = TypeRange.chrome
    primary.followsTextSize()
    secondary.followsTextSize()
    glass.layer.cornerRadius = 26
    glass.layer.cornerCurve = .continuous
    glass.clipsToBounds = true
    glass.translatesAutoresizingMaskIntoConstraints = false
    addSubview(glass)
    caption.font = .scaled(15, .medium, .digits)
    caption.adjustsFontForContentSizeCategory = true
    caption.textColor = Palette.text
    caption.lineBreakMode = .byTruncatingTail
    caption.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    caption.setContentHuggingPriority(.defaultLow, for: .horizontal)
    primary.setContentHuggingPriority(.required, for: .horizontal)
    secondary.setContentHuggingPriority(.required, for: .horizontal)
    caption.accessibilityIdentifier = "ask.bar.caption"
    primary.accessibilityIdentifier = "ask.bar.primary"
    secondary.accessibilityIdentifier = "ask.bar.secondary"
    primary.addAction(UIAction { [weak self] _ in self?.tapPrimary() }, for: .primaryActionTriggered)
    secondary.addAction(UIAction { [weak self] _ in self?.tapSecondary() }, for: .primaryActionTriggered)
    let row = UIStackView(arrangedSubviews: [caption, secondary, primary])
    row.spacing = 4
    row.setCustomSpacing(10, after: secondary)
    row.alignment = .center
    row.translatesAutoresizingMaskIntoConstraints = false
    glass.contentView.addSubview(row)
    NSLayoutConstraint.activate([
      glass.topAnchor.constraint(equalTo: topAnchor),
      glass.bottomAnchor.constraint(equalTo: bottomAnchor),
      glass.leadingAnchor.constraint(equalTo: leadingAnchor),
      glass.trailingAnchor.constraint(equalTo: trailingAnchor),
      glass.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
      primary.heightAnchor.constraint(equalToConstant: 36),
      secondary.heightAnchor.constraint(equalToConstant: 36),
      row.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor, constant: 20),
      row.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor, constant: -8),
      row.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 8),
      row.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -8),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ state: AskBarState, busy: Bool, failed: Bool) {
    self.state = state
    caption.textColor = failed ? .systemRed : Palette.text
    switch state {
    case .draft(let answered, let total, let blank):
      caption.text = failed ? String(localized: "ask.bar.failed") : String(localized: "ask.bar.answered \(answered) \(total)")
      configure(primary, title: failed ? String(localized: "ask.bar.retry") : String(localized: "ask.bar.submit"), busy: busy)
      configure(secondary, title: String(localized: "ask.bar.blank \(blank.count)"), busy: false)
      secondary.isHidden = blank.isEmpty || failed
    case .approval:
      caption.text = failed ? String(localized: "ask.bar.failed") : String(localized: "ask.bar.approval")
      configure(secondary, title: String(localized: "ask.bar.revise"), busy: false)
      configure(primary, title: String(localized: "ask.bar.approve"), busy: busy)
      secondary.isHidden = false
    case .submitted(let canWithdraw):
      caption.text = failed ? String(localized: "ask.bar.failed") : String(localized: "ask.bar.waiting")
      configure(primary, title: String(localized: "ask.bar.withdraw"), busy: busy, prominent: false)
      primary.isHidden = !canWithdraw
      secondary.isHidden = true
    }
    if case .submitted = state {} else { primary.isHidden = false }
    primary.isEnabled = !busy
    secondary.isEnabled = !busy
  }

  private func configure(_ button: UIButton, title: String, busy: Bool, prominent: Bool = true) {
    var config = BarButton.pill(prominent: button === primary ? prominent : false, title: title)
    if button === secondary, case .draft = state {
      config.baseBackgroundColor = .clear
      config.baseForegroundColor = Palette.accent
      config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
    }
    config.showsActivityIndicator = busy
    button.configuration = config
  }

  private func tapPrimary() {
    switch state {
    case .draft: onSubmit?()
    case .approval: onDecide?("approve")
    case .submitted: onWithdraw?()
    case nil: break
    }
  }

  private func tapSecondary() {
    switch state {
    case .approval: onDecide?("revise")
    case .draft: onJump?()
    default: break
    }
  }
}
