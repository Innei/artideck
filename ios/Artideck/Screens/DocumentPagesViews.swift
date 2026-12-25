import ArtideckKit
import UIKit

/// The title of a document with pages, which opens its page tree: the groups as sections, the page shown ticked.
final class PageSwitcher: UIButton {
  init(pages: DocumentPages, open: @escaping (String) -> Void) {
    super.init(frame: .zero)
    var config = UIButton.Configuration.plain()
    config.title = pages.currentEntry?.title ?? pages.title
    config.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
    config.imagePlacement = .trailing
    config.imagePadding = 4
    config.baseForegroundColor = Palette.text
    config.titleLineBreakMode = .byTruncatingTail
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var attributes = attributes
      attributes.font = UIFont.preferredFont(forTextStyle: .headline)
      return attributes
    }
    configuration = config
    showsMenuAsPrimaryAction = true
    accessibilityIdentifier = "document.pages"
    accessibilityHint = String(localized: "document.pages")
    menu = UIMenu(title: pages.title, children: pages.sections.map { section in
      UIMenu(title: section.groups.joined(separator: " / "), options: .displayInline, children: section.entries.map { entry in
        UIAction(title: entry.title, state: entry.page == pages.current ? .on : .off) { _ in open(entry.page) }
      })
    })
    widthAnchor.constraint(lessThanOrEqualToConstant: 240).isActive = true
  }

  required init?(coder: NSCoder) { nil }
}

/// The pages before and after this one, as two text links under a thin line at the end of the page.
final class PagerFooter: UIView {
  init(pages: DocumentPages, open: @escaping (String) -> Void) {
    super.init(frame: .zero)
    let line = UIView()
    line.backgroundColor = Palette.separator
    line.translatesAutoresizingMaskIntoConstraints = false
    addSubview(line)
    let row = UIStackView(arrangedSubviews: [
      Self.link(pages.previous, label: String(localized: "document.pager.previous"), leading: true, open: open),
      Self.link(pages.next, label: String(localized: "document.pager.next"), leading: false, open: open),
    ])
    row.distribution = .fillEqually
    row.spacing = 16
    row.alignment = .top
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      line.topAnchor.constraint(equalTo: topAnchor),
      line.leadingAnchor.constraint(equalTo: leadingAnchor),
      line.trailingAnchor.constraint(equalTo: trailingAnchor),
      line.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
      row.topAnchor.constraint(equalTo: line.bottomAnchor, constant: 14),
      row.leadingAnchor.constraint(equalTo: leadingAnchor),
      row.trailingAnchor.constraint(equalTo: trailingAnchor),
      row.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
  }

  required init?(coder: NSCoder) { nil }

  private static func link(_ entry: DocumentPages.Entry?, label: String, leading: Bool, open: @escaping (String) -> Void) -> UIView {
    guard let entry else { return UIView() }
    return PagerLink(entry: entry, label: label, leading: leading) { open(entry.page) }
  }
}

/// One of the two page links: a small "Previous" or "Next" over the page's title.
private final class PagerLink: UIControl {
  private let action: () -> Void

  init(entry: DocumentPages.Entry, label: String, leading: Bool, action: @escaping () -> Void) {
    self.action = action
    super.init(frame: .zero)
    let caption = UILabel()
    caption.text = label
    caption.font = .scaled(12)
    caption.adjustsFontForContentSizeCategory = true
    caption.textColor = Palette.textTertiary
    let title = UILabel()
    title.text = entry.title
    title.font = .scaled(15)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = Palette.text
    title.numberOfLines = 2
    title.lineBreakMode = .byTruncatingTail
    let stack = UIStackView(arrangedSubviews: [caption, title])
    stack.axis = .vertical
    stack.spacing = 2
    stack.alignment = leading ? .leading : .trailing
    stack.isUserInteractionEnabled = false
    stack.translatesAutoresizingMaskIntoConstraints = false
    title.textAlignment = leading ? .natural : .right
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
      stack.leadingAnchor.constraint(equalTo: leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor),
    ])
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityLabel = "\(label): \(entry.title)"
    accessibilityIdentifier = leading ? "document.pager.previous" : "document.pager.next"
    addAction(UIAction { [weak self] _ in self?.action() }, for: .touchUpInside)
  }

  required init?(coder: NSCoder) { nil }

  override var isHighlighted: Bool {
    didSet { alpha = isHighlighted ? 0.5 : 1 }
  }
}
