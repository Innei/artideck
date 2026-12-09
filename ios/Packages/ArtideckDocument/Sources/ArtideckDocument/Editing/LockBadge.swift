import ArtideckKit
import UIKit

@MainActor
enum LockBadge {
  static func update(_ view: UIView, locked: Bool) {
    let existing = view.subviews.lazy.compactMap { $0 as? LockBadgeView }.first
    guard locked else {
      existing?.removeFromSuperview()
      return
    }
    guard existing == nil else { return }
    let badge = LockBadgeView()
    badge.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(badge)
    let frame = (view as? UIScrollView)?.frameLayoutGuide
    NSLayoutConstraint.activate([
      badge.topAnchor.constraint(equalTo: frame?.topAnchor ?? view.topAnchor, constant: 0),
      badge.trailingAnchor.constraint(equalTo: frame?.trailingAnchor ?? view.trailingAnchor, constant: 0),
      badge.widthAnchor.constraint(equalToConstant: 22),
      badge.heightAnchor.constraint(equalToConstant: 22),
    ])
  }
}

final class LockBadgeView: UIButton {
  override init(frame: CGRect) {
    super.init(frame: frame)
    let text = String(localized: "document.locked", bundle: .module)
    var config = UIButton.Configuration.filled()
    config.image = UIImage(systemName: "lock.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold))
    config.baseBackgroundColor = DocumentPalette.surface
    config.baseForegroundColor = DocumentPalette.textSecondary
    config.cornerStyle = .capsule
    config.contentInsets = .zero
    configuration = config
    menu = UIMenu(children: [UIAction(title: text, image: UIImage(systemName: "desktopcomputer"), attributes: .disabled) { _ in }])
    showsMenuAsPrimaryAction = true
    accessibilityLabel = text
    accessibilityIdentifier = "document.locked"
  }

  required init?(coder: NSCoder) { nil }
}
