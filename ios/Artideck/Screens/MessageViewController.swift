import ArtideckKit
import UIKit

struct MessageAction {
  let title: String
  let handler: () -> Void
}

struct MessageContent {
  var symbol: String
  var title: String
  var body: String
  var detail: String?
  var primary: MessageAction?
  var secondary: MessageAction?
}

final class MessageViewController: UIViewController {
  private let content: MessageContent
  private var buttons: [UIButton] = []

  init(_ content: MessageContent) {
    self.content = content
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  var busy = false {
    didSet { buttons.forEach { $0.isEnabled = !busy } }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.largeTitleDisplayMode = .never

    let tile = UIView()
    tile.backgroundColor = Palette.surface
    tile.layer.cornerRadius = 16
    tile.layer.cornerCurve = .continuous
    let glyph = UIImageView(image: UIImage(systemName: content.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)))
    glyph.tintColor = Palette.textSecondary
    for item in [tile, glyph] { item.translatesAutoresizingMaskIntoConstraints = false }
    tile.addSubview(glyph)

    let title = label(content.title, font: .scaled(22, .bold), color: Palette.text)
    let body = label(content.body, font: .scaled(16), color: Palette.textSecondary)
    let stack = UIStackView(arrangedSubviews: [tile, title, body])
    stack.axis = .vertical
    stack.alignment = .center
    stack.setCustomSpacing(22, after: tile)
    stack.setCustomSpacing(10, after: title)
    if let detail = content.detail {
      let mono = label(detail, font: .scaled(12, .regular, .monospaced), color: Palette.textTertiary)
      mono.lineBreakMode = .byTruncatingMiddle
      mono.numberOfLines = 1
      stack.setCustomSpacing(6, after: body)
      stack.addArrangedSubview(mono)
    }
    if let primary = content.primary {
      let button = Self.filled(primary)
      buttons.append(button)
      stack.setCustomSpacing(30, after: stack.arrangedSubviews.last!)
      stack.addArrangedSubview(button)
      button.heightAnchor.constraint(equalToConstant: 50).isActive = true
      button.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }
    if let secondary = content.secondary {
      let button = Self.plain(secondary)
      buttons.append(button)
      stack.setCustomSpacing(6, after: stack.arrangedSubviews.last!)
      stack.addArrangedSubview(button)
      button.heightAnchor.constraint(equalToConstant: 44).isActive = true
    }
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    let readable = view.readableContentGuide
    NSLayoutConstraint.activate([
      tile.widthAnchor.constraint(equalToConstant: 56),
      tile.heightAnchor.constraint(equalToConstant: 56),
      glyph.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
      glyph.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
      stack.leadingAnchor.constraint(equalTo: readable.leadingAnchor, constant: 8),
      stack.trailingAnchor.constraint(equalTo: readable.trailingAnchor, constant: -8),
      stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor, constant: -10),
    ])
  }

  private func label(_ text: String, font: UIFont, color: UIColor) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = font
    label.adjustsFontForContentSizeCategory = true
    label.textColor = color
    label.textAlignment = .center
    label.numberOfLines = 0
    return label
  }

  private static func filled(_ action: MessageAction) -> UIButton {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .capsule
    config.baseBackgroundColor = Palette.text
    config.baseForegroundColor = Palette.background
    config.title = action.title
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(17, .semibold)
      return next
    }
    let button = UIButton(configuration: config, primaryAction: UIAction { _ in action.handler() })
    button.followsTextSize()
    return button
  }

  private static func plain(_ action: MessageAction) -> UIButton {
    var config = UIButton.Configuration.plain()
    config.baseForegroundColor = Palette.accent
    config.title = action.title
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(16)
      return next
    }
    let button = UIButton(configuration: config, primaryAction: UIAction { _ in action.handler() })
    button.followsTextSize()
    return button
  }
}
