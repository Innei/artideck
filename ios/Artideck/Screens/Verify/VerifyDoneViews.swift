import ArtideckKit
import UIKit

/// What a report with nothing left for you says in place of the 等你 list.
final class VerifyDoneCard: UIView {
  init(agent: String) {
    super.init(frame: .zero)
    backgroundColor = Palette.surface
    layer.cornerRadius = 20
    layer.cornerCurve = .continuous
    accessibilityIdentifier = "verify.done"
    let mark = UIImageView(image: UIImage(systemName: "checkmark.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .regular)))
    mark.tintColor = Palette.live
    mark.contentMode = .center
    let title = VerifyText.label(String(localized: "verify.done.title"), size: 18, weight: .semibold, color: Palette.text)
    let body = VerifyText.label(String(localized: "verify.done.sent \(agent)") + "\n" + String(localized: "verify.done.fix"), size: 15, color: Palette.textSecondary)
    for label in [title, body] { label.textAlignment = .center }
    let column = UIStackView(arrangedSubviews: [mark, title, body])
    column.axis = .vertical
    column.alignment = .center
    column.spacing = 4
    column.setCustomSpacing(10, after: mark)
    column.translatesAutoresizingMaskIntoConstraints = false
    addSubview(column)
    NSLayoutConstraint.activate([
      column.topAnchor.constraint(equalTo: topAnchor, constant: 24),
      column.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24),
      column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
      column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
    ])
  }

  required init?(coder: NSCoder) { nil }
}

/// A row that names a section and its count, and opens the section's cards under it.
final class VerifyDisclosure: UIStackView {
  private let content = UIStackView()
  private let count = UILabel()
  private let chevron = UIImageView()
  private let makeViews: () -> [UIView]
  private var filled = false

  init(title: String, count number: Int, id: String, views: @escaping () -> [UIView]) {
    makeViews = views
    super.init(frame: .zero)
    axis = .vertical
    let line = UIView()
    line.backgroundColor = Palette.separator
    line.heightAnchor.constraint(equalToConstant: 1).isActive = true
    let name = VerifyText.label(title, size: 17, weight: .semibold, color: Palette.text)
    count.text = "\(number)"
    count.font = .scaled(17, .regular, .digits)
    count.adjustsFontForContentSizeCategory = true
    count.textColor = Palette.textSecondary
    chevron.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
    chevron.tintColor = Palette.textSecondary
    chevron.setContentHuggingPriority(.required, for: .horizontal)
    count.setContentHuggingPriority(.required, for: .horizontal)
    let row = UIStackView(arrangedSubviews: [name, count, chevron])
    row.spacing = 6
    row.alignment = .center
    row.isLayoutMarginsRelativeArrangement = true
    row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 18, leading: 8, bottom: 18, trailing: 8)
    let button = UIButton(type: .custom)
    button.accessibilityIdentifier = id
    button.accessibilityTraits = .button
    button.isAccessibilityElement = true
    button.accessibilityLabel = title
    button.accessibilityValue = "\(number)"
    row.isUserInteractionEnabled = false
    row.translatesAutoresizingMaskIntoConstraints = false
    button.addSubview(row)
    NSLayoutConstraint.activate([
      row.topAnchor.constraint(equalTo: button.topAnchor),
      row.bottomAnchor.constraint(equalTo: button.bottomAnchor),
      row.leadingAnchor.constraint(equalTo: button.leadingAnchor),
      row.trailingAnchor.constraint(equalTo: button.trailingAnchor),
    ])
    button.addAction(UIAction { [weak self] _ in self?.flip() }, for: .primaryActionTriggered)
    content.axis = .vertical
    content.spacing = 12
    content.isHidden = true
    content.isLayoutMarginsRelativeArrangement = true
    content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 16, trailing: 0)
    addArrangedSubview(line)
    addArrangedSubview(button)
    addArrangedSubview(content)
  }

  required init(coder: NSCoder) { fatalError() }

  private func flip() {
    if !filled {
      filled = true
      makeViews().forEach(content.addArrangedSubview)
    }
    content.isHidden.toggle()
    chevron.transform = content.isHidden ? .identity : CGAffineTransform(rotationAngle: .pi / 2)
  }
}
