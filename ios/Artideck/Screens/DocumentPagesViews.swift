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

