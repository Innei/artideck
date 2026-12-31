import ArtideckKit
import UIKit

final class OverviewFooter: UIView {
  var onSubmit: (() -> Void)?
  private let glass = UIVisualEffectView(effect: UIGlassEffect())
  private let progress = UILabel()
  private let remaining = UILabel()
  private let submit = UIButton(type: .system)

  override init(frame: CGRect) {
    super.init(frame: frame)
    maximumContentSizeCategory = TypeRange.chrome
    submit.followsTextSize()
    glass.layer.cornerRadius = 26
    glass.layer.cornerCurve = .continuous
    glass.clipsToBounds = true
    progress.font = .scaled(15, .semibold, .digits)
    progress.adjustsFontForContentSizeCategory = true
    progress.textColor = Palette.text
    remaining.font = .scaled(13)
    remaining.adjustsFontForContentSizeCategory = true
    remaining.textColor = Palette.textSecondary
    remaining.lineBreakMode = .byTruncatingTail
    submit.accessibilityIdentifier = "artboard.overview.submit"
    submit.setContentHuggingPriority(.required, for: .horizontal)
    submit.setContentCompressionResistancePriority(.required, for: .horizontal)
    submit.addAction(UIAction { [weak self] _ in self?.onSubmit?() }, for: .primaryActionTriggered)
    let text = UIStackView(arrangedSubviews: [progress, remaining])
    text.axis = .vertical
    text.spacing = 1
    let row = UIStackView(arrangedSubviews: [text, submit])
    row.alignment = .center
    row.spacing = 12
    for view in [glass, row] as [UIView] { view.translatesAutoresizingMaskIntoConstraints = false }
    addSubview(glass)
    glass.contentView.addSubview(row)
    NSLayoutConstraint.activate([
      glass.topAnchor.constraint(equalTo: topAnchor),
      glass.bottomAnchor.constraint(equalTo: bottomAnchor),
      glass.leadingAnchor.constraint(equalTo: leadingAnchor),
      glass.trailingAnchor.constraint(equalTo: trailingAnchor),
      row.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 10),
      row.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -10),
      row.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor, constant: 18),
      row.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor, constant: -10),
      submit.heightAnchor.constraint(equalToConstant: 44),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(state: RoundState, received: Bool, correcting: Bool, chosen: Int, total: Int, missing: [String], canAct: Bool) {
    progress.text = String(localized: "artboard.overview.chosen \(chosen) \(total)")
    let list = missing.joined(separator: String(localized: "artboard.list.separator"))
    remaining.text = state == .open && !missing.isEmpty ? String(localized: "artboard.overview.remaining \(list)") : nil
    remaining.isHidden = remaining.text == nil
    let complete = chosen == total && total > 0
    switch state {
    case .submitted where received:
      submit.configuration = BarButton.pill(prominent: false, title: String(localized: "artboard.correct"), image: "pencil")
      submit.isEnabled = canAct
    case .submitted:
      submit.configuration = BarButton.pill(prominent: false, title: String(localized: "artboard.withdraw"), image: "arrow.uturn.backward")
      submit.isEnabled = canAct
    case .open:
      submit.configuration = BarButton.pill(prominent: complete, title: String(localized: correcting ? "artboard.sendCorrection" : "artboard.submitRound"))
      submit.isEnabled = canAct && complete
    case .closed:
      submit.configuration = BarButton.pill(prominent: false, title: String(localized: "artboard.closed"))
      submit.isEnabled = false
    }
  }

  func hold() {
    submit.isEnabled = false
  }
}
