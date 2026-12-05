import Lexical
import UIKit

@MainActor
public final class FormatBar: UIView {
  public var onDismiss: (() -> Void)?
  private weak var editor: Editor?

  public init(editor: Editor) {
    self.editor = editor
    super.init(frame: CGRect(x: 0, y: 0, width: 0, height: 64))
    let glass = UIVisualEffectView(effect: UIGlassEffect())
    glass.cornerConfiguration = .capsule()
    glass.translatesAutoresizingMaskIntoConstraints = false
    addSubview(glass)
    let formats = UIStackView(arrangedSubviews: [
      button(title: "B", font: .systemFont(ofSize: 17, weight: .bold), label: String(localized: "document.format.bold", bundle: .module)) { [weak self] in
        self?.editor?.dispatchCommand(type: .formatText, payload: TextFormatType.bold)
      },
      button(title: "I", font: UIFont(name: "Georgia-Italic", size: 18) ?? .italicSystemFont(ofSize: 17), label: String(localized: "document.format.italic", bundle: .module)) { [weak self] in
        self?.editor?.dispatchCommand(type: .formatText, payload: TextFormatType.italic)
      },
      menuButton(symbol: "textformat.size", label: String(localized: "document.format.heading", bundle: .module), menu: headingMenu()),
      menuButton(symbol: "list.bullet", label: String(localized: "document.format.list", bundle: .module), menu: listMenu()),
      button(symbol: "text.quote", label: String(localized: "document.format.quote", bundle: .module)) { [weak self] in self?.apply(.quote) },
    ])
    let dismiss = button(symbol: "keyboard.chevron.compact.down", label: String(localized: "document.format.dismiss", bundle: .module)) { [weak self] in
      self?.onDismiss?()
    }
    let row = UIStackView(arrangedSubviews: [formats, UIView(), dismiss])
    row.alignment = .center
    row.translatesAutoresizingMaskIntoConstraints = false
    glass.contentView.addSubview(row)
    NSLayoutConstraint.activate([
      glass.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      glass.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      glass.topAnchor.constraint(equalTo: topAnchor),
      glass.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
      row.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor, constant: 4),
      row.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor, constant: -4),
      row.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 4),
      row.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -4),
    ])
  }

  required init?(coder: NSCoder) { nil }

  public override var intrinsicContentSize: CGSize {
    CGSize(width: UIView.noIntrinsicMetric, height: 62)
  }

  private func apply(_ format: BlockFormat) {
    guard let editor else { return }
    try? format.apply(to: editor)
  }

  private func headingMenu() -> UIMenu {
    UIMenu(children: [1, 2, 3].map { level in
      UIAction(title: String(localized: "document.format.heading \(level)", bundle: .module)) { [weak self] _ in self?.apply(.heading(level)) }
    } + [
      UIAction(title: String(localized: "document.format.paragraph", bundle: .module)) { [weak self] _ in self?.apply(.paragraph) },
    ])
  }

  private func listMenu() -> UIMenu {
    UIMenu(children: [
      UIAction(title: String(localized: "document.format.bulleted", bundle: .module), image: UIImage(systemName: "list.bullet")) { [weak self] _ in
        self?.apply(.list(ordered: false))
      },
      UIAction(title: String(localized: "document.format.numbered", bundle: .module), image: UIImage(systemName: "list.number")) { [weak self] _ in
        self?.apply(.list(ordered: true))
      },
    ])
  }

  private func button(title: String? = nil, font: UIFont? = nil, symbol: String? = nil, label: String, action: @escaping () -> Void) -> UIButton {
    let button = base(symbol: symbol, label: label)
    if let title {
      button.configuration?.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font ?? .systemFont(ofSize: 17)]))
    }
    button.addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    return button
  }

  private func menuButton(symbol: String, label: String, menu: UIMenu) -> UIButton {
    let button = base(symbol: symbol, label: label)
    button.menu = menu
    button.showsMenuAsPrimaryAction = true
    return button
  }

  private func base(symbol: String?, label: String) -> UIButton {
    var configuration = UIButton.Configuration.plain()
    configuration.baseForegroundColor = .label
    if let symbol {
      configuration.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular))
    }
    let button = UIButton(configuration: configuration)
    button.accessibilityLabel = label
    NSLayoutConstraint.activate([
      button.widthAnchor.constraint(equalToConstant: 44),
      button.heightAnchor.constraint(equalToConstant: 44),
    ])
    return button
  }
}
