import ArtideckKit
import UIKit

final class FlowDock: UIView {
  var onBack: (() -> Void)?
  var onNext: (() -> Void)?
  let more = UIButton(configuration: .glass())
  private let back = UIButton(configuration: .glass())
  private let nextButton = UIButton(configuration: BarButton.pill(prominent: true, title: nil))
  private let badge = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    maximumContentSizeCategory = TypeRange.chrome
    nextButton.followsTextSize()
    round(back, "chevron.left", String(localized: "artboard.flow.back"), "artboard.flow.back")
    round(more, "ellipsis", String(localized: "artboard.flow.more"), "artboard.flow.more")
    back.addAction(UIAction { [weak self] _ in self?.onBack?() }, for: .primaryActionTriggered)
    more.showsMenuAsPrimaryAction = true
    nextButton.accessibilityIdentifier = "artboard.flow.next"
    nextButton.addAction(UIAction { [weak self] _ in self?.onNext?() }, for: .primaryActionTriggered)
    badge.font = .scaled(10, .bold, .digits)
    badge.adjustsFontForContentSizeCategory = true
    badge.textColor = .white
    badge.textAlignment = .center
    badge.backgroundColor = Palette.accent
    badge.layer.cornerRadius = 8
    badge.layer.masksToBounds = true
    badge.isUserInteractionEnabled = false
    badge.isHidden = true
    badge.accessibilityIdentifier = "artboard.flow.badge"
    for view in [back, nextButton, more, badge] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      addSubview(view)
    }
    NSLayoutConstraint.activate([
      back.leadingAnchor.constraint(equalTo: leadingAnchor),
      back.centerYAnchor.constraint(equalTo: centerYAnchor),
      back.widthAnchor.constraint(equalToConstant: 48),
      back.heightAnchor.constraint(equalToConstant: 48),
      more.trailingAnchor.constraint(equalTo: trailingAnchor),
      more.centerYAnchor.constraint(equalTo: centerYAnchor),
      more.widthAnchor.constraint(equalToConstant: 48),
      more.heightAnchor.constraint(equalToConstant: 48),
      nextButton.centerXAnchor.constraint(equalTo: centerXAnchor),
      nextButton.centerYAnchor.constraint(equalTo: centerYAnchor),
      nextButton.heightAnchor.constraint(equalToConstant: 48),
      nextButton.leadingAnchor.constraint(greaterThanOrEqualTo: back.trailingAnchor, constant: 12),
      nextButton.trailingAnchor.constraint(lessThanOrEqualTo: more.leadingAnchor, constant: -12),
      badge.topAnchor.constraint(equalTo: more.topAnchor, constant: -2),
      badge.trailingAnchor.constraint(equalTo: more.trailingAnchor, constant: 2),
      badge.heightAnchor.constraint(equalToConstant: 16),
      badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 16),
      heightAnchor.constraint(equalToConstant: 52),
    ])
  }

  required init?(coder: NSCoder) { nil }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let hit = super.hitTest(point, with: event)
    return hit === self ? nil : hit
  }

  func show(next title: String?, comments: Int) {
    nextButton.isHidden = title == nil
    nextButton.configuration?.title = title
    nextButton.configuration?.image = title == nil ? nil : UIImage(systemName: "arrow.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
    nextButton.configuration?.imagePlacement = .trailing
    badge.isHidden = comments == 0
    badge.text = comments > 99 ? "99+" : " \(comments) "
  }

  private func round(_ button: UIButton, _ symbol: String, _ label: String, _ id: String) {
    button.configuration?.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
    button.configuration?.cornerStyle = .capsule
    button.configuration?.baseForegroundColor = Palette.text
    button.accessibilityLabel = label
    button.accessibilityIdentifier = id
  }
}

final class FlowStage: UIView {
  var onTouch: (() -> Void)?

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    if event?.type == .touches { onTouch?() }
    return super.hitTest(point, with: event)
  }
}
