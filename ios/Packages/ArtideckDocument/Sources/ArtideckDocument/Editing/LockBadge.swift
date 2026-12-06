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
      badge.topAnchor.constraint(equalTo: frame?.topAnchor ?? view.topAnchor, constant: 6),
      badge.trailingAnchor.constraint(equalTo: frame?.trailingAnchor ?? view.trailingAnchor, constant: -6),
    ])
  }
}

final class LockBadgeView: UIView {
  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = DocumentPalette.surface
    layer.cornerRadius = 10
    layer.cornerCurve = .continuous
    let icon = UIImageView(image: UIImage(systemName: "lock", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)))
    icon.tintColor = DocumentPalette.textSecondary
    let label = UILabel()
    label.text = String(localized: "document.locked", bundle: .module)
    label.font = .scaled(12)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = DocumentPalette.textSecondary
    let row = UIStackView(arrangedSubviews: [icon, label])
    row.spacing = 4
    row.alignment = .center
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
      row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
      row.topAnchor.constraint(equalTo: topAnchor, constant: 3),
      row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
    ])
    isAccessibilityElement = true
    accessibilityLabel = label.text
  }

  required init?(coder: NSCoder) { nil }
}
