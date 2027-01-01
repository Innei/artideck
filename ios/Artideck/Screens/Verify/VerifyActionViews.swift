import ArtideckKit
import UIKit

/// The verdict buttons on a card that waits for you.
@MainActor
enum VerifyButtons {
  static func filled(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.baseBackgroundColor = Palette.text
    config.baseForegroundColor = Palette.background
    return make(config, title: title, symbol: symbol, id: id, action: action)
  }

  static func outlined(_ title: String, symbol: String?, id: String, action: @escaping () -> Void) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.baseBackgroundColor = Palette.background
    config.baseForegroundColor = Palette.text
    config.background.strokeColor = Palette.separator
    config.background.strokeWidth = 1
    return make(config, title: title, symbol: symbol, id: id, action: action)
  }

  private static func make(_ base: UIButton.Configuration, title: String, symbol: String?, id: String, action: @escaping () -> Void) -> UIButton {
    var config = base
    config.cornerStyle = .capsule
    config.title = title
    config.image = symbol.map { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)) } ?? nil
    config.imagePadding = 6
    config.contentInsets = NSDirectionalEdgeInsets(top: 9, leading: 16, bottom: 9, trailing: 18)
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(15, .semibold)
      return next
    }
    let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    button.followsTextSize()
    button.accessibilityIdentifier = id
    return button
  }

  /// Buttons side by side, leading, at their own width.
  static func row(_ buttons: [UIButton]) -> UIView {
    let row = UIStackView(arrangedSubviews: buttons + [UIView()])
    row.spacing = 10
    row.alignment = .center
    return row
  }
}

/// A card folded into one line once you passed its claim or waived its gap: it stays where it was until the
/// report is opened again, and takes back the verdict when the hub can.
final class VerifyDoneRow: UIView {
  init(title: String, waived: Bool, undo: (() -> Void)?) {
    super.init(frame: .zero)
    backgroundColor = Palette.surface
    layer.cornerRadius = 14
    layer.cornerCurve = .continuous
    let mark = UIImageView(image: UIImage(systemName: waived ? "minus.circle" : "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)))
    mark.tintColor = waived ? Palette.textSecondary : Palette.live
    mark.setContentHuggingPriority(.required, for: .horizontal)
    let name = VerifyText.label(title, size: 15, color: Palette.textSecondary)
    name.numberOfLines = 1
    name.lineBreakMode = .byTruncatingTail
    name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let state = VerifyText.label(String(localized: waived ? "verify.waived" : "verify.passed"), size: 15, weight: .medium, color: waived ? Palette.textSecondary : Palette.live)
    state.setContentCompressionResistancePriority(.required, for: .horizontal)
    state.accessibilityIdentifier = waived ? "verify.row.waived" : "verify.row.passed"
    let line = UIStackView(arrangedSubviews: [mark, name, state])
    line.spacing = 10
    line.alignment = .center
    line.setCustomSpacing(16, after: name)
    if let undo {
      var config = UIButton.Configuration.plain()
      config.title = String(localized: "verify.undo")
      config.baseForegroundColor = Palette.accent
      config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 0)
      config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
        var next = attributes
        next.font = .scaled(15, .medium)
        return next
      }
      let button = UIButton(configuration: config, primaryAction: UIAction { _ in undo() })
      button.followsTextSize()
      button.setContentCompressionResistancePriority(.required, for: .horizontal)
      button.accessibilityIdentifier = "verify.undo"
      line.addArrangedSubview(button)
    }
    line.translatesAutoresizingMaskIntoConstraints = false
    addSubview(line)
    NSLayoutConstraint.activate([
      line.topAnchor.constraint(equalTo: topAnchor, constant: 12),
      line.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
      line.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
      line.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
    ])
  }

  required init?(coder: NSCoder) { nil }
}

/// Holds one entry of the 等你 list in its place and swaps what it shows as the entry is judged.
final class VerifySlot: UIView {
  let id: String
  private(set) var look: String?

  init(id: String) {
    self.id = id
    super.init(frame: .zero)
  }

  required init?(coder: NSCoder) { nil }

  func show(_ view: UIView, look next: String) {
    guard next != look else { return }
    look = next
    subviews.forEach { $0.removeFromSuperview() }
    view.translatesAutoresizingMaskIntoConstraints = false
    addSubview(view)
    NSLayoutConstraint.activate([
      view.topAnchor.constraint(equalTo: topAnchor),
      view.bottomAnchor.constraint(equalTo: bottomAnchor),
      view.leadingAnchor.constraint(equalTo: leadingAnchor),
      view.trailingAnchor.constraint(equalTo: trailingAnchor),
    ])
  }
}

/// The glass 等你 · N capsule: each tap brings the next entry that waits for you to the middle of the screen.
@MainActor
final class VerifyNextButton {
  private let button = UIButton(type: .system)
  let item: UIBarButtonItem

  init(action: @escaping () -> Void) {
    var config = UIButton.Configuration.plain()
    config.image = UIImage(systemName: "arrow.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold))
    config.imagePlacement = .trailing
    config.imagePadding = 8
    config.baseForegroundColor = Palette.text
    config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(16, .semibold, .digits)
      return next
    }
    button.configuration = config
    button.maximumContentSizeCategory = TypeRange.chrome
    button.followsTextSize()
    button.accessibilityIdentifier = "verify.next"
    button.addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    item = UIBarButtonItem(customView: button)
  }

  func show(count: Int) {
    button.configuration?.title = String(localized: "verify.next \(count)")
    item.isHidden = count == 0
  }
}
