import UIKit

/// The round comments button over a document's page, with the count of open threads on its corner.
final class CommentsFab: UIView {
  private let button = UIButton(configuration: .glass())
  private let badge = UILabel()

  init(action: @escaping () -> Void) {
    super.init(frame: .zero)
    var config = UIButton.Configuration.glass()
    config.image = UIImage(systemName: "bubble.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular))
    config.baseForegroundColor = Palette.text
    config.cornerStyle = .capsule
    button.configuration = config
    button.accessibilityIdentifier = "document.comments"
    button.accessibilityLabel = String(localized: "comments.title")
    button.addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    badge.font = .systemFont(ofSize: 11.5, weight: .semibold)
    badge.textColor = .white
    badge.textAlignment = .center
    badge.backgroundColor = Palette.accent
    badge.layer.cornerRadius = 10
    badge.layer.masksToBounds = true
    badge.isHidden = true
    badge.accessibilityIdentifier = "document.comments.count"
    for view in [button, badge] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      addSubview(view)
    }
    NSLayoutConstraint.activate([
      button.topAnchor.constraint(equalTo: topAnchor),
      button.bottomAnchor.constraint(equalTo: bottomAnchor),
      button.leadingAnchor.constraint(equalTo: leadingAnchor),
      button.trailingAnchor.constraint(equalTo: trailingAnchor),
      button.widthAnchor.constraint(equalToConstant: 56),
      button.heightAnchor.constraint(equalToConstant: 56),
      badge.heightAnchor.constraint(equalToConstant: 20),
      badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 20),
      badge.topAnchor.constraint(equalTo: topAnchor, constant: -2),
      badge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 2),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(count: Int) {
    badge.isHidden = count == 0
    // Padded so a two-digit count keeps round ends.
    badge.text = count > 9 ? " \(count) " : "\(count)"
    button.accessibilityValue = count > 0 ? "\(count)" : nil
  }
}
