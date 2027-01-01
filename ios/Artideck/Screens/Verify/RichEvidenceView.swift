import ArtideckKit
import UIKit

/// A verify report's rich evidence, drawn natively and read-only from `RichBlocks`. Blocks it does not
/// draw show their text and a way to the web page.
final class RichEvidenceView: UIStackView, UITextViewDelegate {
  private let contentBase: URL?
  private let openURL: (URL) -> Void
  private let webPage: URL?
  /// The claim's results were found to meet what was expected, so each step's expectation gets a check.
  private let matched: Bool

  init(blocks: [RichBlock], contentBase: URL?, webPage: URL?, matched: Bool = false, openURL: @escaping (URL) -> Void) {
    self.contentBase = contentBase
    self.openURL = openURL
    self.webPage = webPage
    self.matched = matched
    super.init(frame: .zero)
    axis = .vertical
    spacing = 10
    blocks.forEach { addArrangedSubview(view(for: $0)) }
  }

  required init(coder: NSCoder) { fatalError() }

  private func view(for block: RichBlock) -> UIView {
    switch block {
    case .paragraph(let inlines):
      return text(Self.attributed(inlines, size: 15))
    case .heading(let level, let inlines):
      return text(Self.attributed(inlines, size: level <= 2 ? 18 : 16, weight: .semibold))
    case .list(let list):
      return text(Self.attributed(list, depth: 0))
    case .table(let rows):
      return VerifyStepCards.make(rows, matched: matched, cell: { [unowned self] cell, size, weight, check in cellView(cell, size: size, weight: weight, check: check) }) ?? table(rows)
    case .code(_, let code):
      return codeBox(code)
    case .image(let src, let alt, let caption):
      return image(src: src, alt: alt, caption: caption)
    case .alert(let kind, let blocks):
      return barred(blocks, color: Self.alertColor(kind))
    case .details(let summary, let open, let blocks):
      return details(summary: summary, open: open, blocks: blocks)
    case .steps(let steps):
      let column = UIStackView()
      column.axis = .vertical
      column.spacing = 8
      for (index, step) in steps.enumerated() {
        column.addArrangedSubview(text(NSAttributedString(string: "\(index + 1). \(step.title)", attributes: Self.base(15, .semibold))))
        column.addArrangedSubview(RichEvidenceView(blocks: step.blocks, contentBase: contentBase, webPage: webPage, openURL: openURL))
      }
      return column
    case .quote(let blocks):
      return barred(blocks, color: Palette.separator)
    case .rule:
      let line = UIView()
      line.backgroundColor = Palette.separator
      line.heightAnchor.constraint(equalToConstant: 1).isActive = true
      return line
    case .unsupported(_, let plain):
      let column = UIStackView(arrangedSubviews: [text(NSAttributedString(string: plain, attributes: Self.base(14, color: Palette.textSecondary)))])
      column.axis = .vertical
      column.alignment = .leading
      if let webPage {
        var config = UIButton.Configuration.plain()
        config.title = String(localized: "access.openInSafari")
        config.contentInsets = .zero
        column.addArrangedSubview(UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.openURL(webPage) }))
      }
      return column
    }
  }

  // MARK: Pieces

  private func text(_ value: NSAttributedString) -> UITextView {
    let view = UITextView()
    view.attributedText = value
    view.isEditable = false
    view.isScrollEnabled = false
    view.backgroundColor = .clear
    view.textContainerInset = .zero
    view.textContainer.lineFragmentPadding = 0
    view.adjustsFontForContentSizeCategory = true
    view.linkTextAttributes = [.foregroundColor: Palette.accent]
    view.delegate = self
    return view
  }

  func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
    guard case .link(let url) = textItem.content else { return defaultAction }
    return UIAction { [weak self] _ in self?.openURL(url) }
  }

  private func table(_ rows: [[RichCell]]) -> UIView {
    let grid = UIStackView()
    grid.axis = .vertical
    grid.spacing = 1
    grid.backgroundColor = Palette.separator
    for row in rows {
      let line = UIStackView()
      line.axis = .horizontal
      line.spacing = 1
      line.distribution = .fillEqually
      for cell in row {
        let content = RichEvidenceView(blocks: cell.blocks, contentBase: contentBase, webPage: webPage, openURL: openURL)
        let box = UIView()
        box.backgroundColor = cell.header ? Palette.surface : Palette.background
        content.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(content)
        NSLayoutConstraint.activate([
          content.topAnchor.constraint(equalTo: box.topAnchor, constant: 6),
          content.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -6),
          content.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 8),
          content.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -8),
          box.widthAnchor.constraint(greaterThanOrEqualToConstant: 96),
        ])
        line.addArrangedSubview(box)
      }
      grid.addArrangedSubview(line)
    }
    let scroll = scrolling(grid, border: true)
    // Columns wrap to the screen's width; only a table too wide for 96 points a column scrolls sideways.
    let fit = grid.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
    fit.priority = .defaultHigh + 1
    fit.isActive = true
    return scroll
  }

  /// A table cell as one run of text when it is a single paragraph, so a check can follow its last word.
  private func cellView(_ cell: RichCell, size: CGFloat, weight: UIFont.Weight, check: Bool) -> UIView {
    let mark = NSAttributedString(string: " ✓", attributes: Self.base(size, .semibold, color: Palette.live))
    if cell.blocks.count == 1, case .paragraph(let inlines) = cell.blocks[0] {
      let value = NSMutableAttributedString(attributedString: Self.attributed(inlines, size: size, weight: weight))
      // A step's card is its own box already: code keeps its face but not its shading.
      value.removeAttribute(.backgroundColor, range: NSRange(location: 0, length: value.length))
      if check { value.append(mark) }
      return text(value)
    }
    let inner = RichEvidenceView(blocks: cell.blocks, contentBase: contentBase, webPage: webPage, openURL: openURL)
    if check { inner.addArrangedSubview(text(mark)) }
    return inner
  }

  private func codeBox(_ code: String) -> UIView {
    let label = UILabel()
    label.text = code
    label.numberOfLines = 0
    label.font = .scaled(12.5, .regular, .monospaced)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = Palette.text
    let box = UIView()
    label.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(label)
    NSLayoutConstraint.activate([
      label.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
      label.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
      label.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
      label.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
    ])
    let scroll = scrolling(box, border: false)
    scroll.backgroundColor = Palette.surface
    return scroll
  }

  /// Wide content scrolls sideways inside the column instead of squeezing.
  private func scrolling(_ content: UIView, border: Bool) -> UIScrollView {
    let scroll = UIScrollView()
    scroll.showsHorizontalScrollIndicator = false
    scroll.layer.cornerRadius = 8
    scroll.layer.cornerCurve = .continuous
    if border {
      scroll.layer.borderWidth = 1
      scroll.layer.borderColor = Palette.separator.cgColor
    }
    content.translatesAutoresizingMaskIntoConstraints = false
    scroll.addSubview(content)
    NSLayoutConstraint.activate([
      content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      content.widthAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor),
      scroll.frameLayoutGuide.heightAnchor.constraint(equalTo: content.heightAnchor),
    ])
    return scroll
  }

  private func image(src: String, alt: String, caption: String?) -> UIView {
    let picture = UIImageView()
    picture.contentMode = .scaleAspectFit
    picture.accessibilityLabel = alt
    picture.backgroundColor = Palette.surface
    picture.layer.cornerRadius = 8
    picture.clipsToBounds = true
    let height = picture.heightAnchor.constraint(equalToConstant: 180)
    height.isActive = true
    if let url = URL(string: src, relativeTo: contentBase)?.absoluteURL {
      Task { @MainActor [weak picture] in
        guard let data = await ImageStore.shared.data(for: url), let loaded = UIImage(data: data), let picture else { return }
        picture.image = loaded
        picture.backgroundColor = .clear
        if loaded.size.width > 0 { height.constant = min(420, picture.bounds.width * loaded.size.height / loaded.size.width) }
      }
    }
    let column = UIStackView(arrangedSubviews: [picture])
    column.axis = .vertical
    column.spacing = 4
    if let caption { column.addArrangedSubview(text(NSAttributedString(string: caption, attributes: Self.base(13, color: Palette.textSecondary)))) }
    return column
  }

  private func barred(_ blocks: [RichBlock], color: UIColor) -> UIView {
    let bar = UIView()
    bar.backgroundColor = color
    bar.widthAnchor.constraint(equalToConstant: 3).isActive = true
    let row = UIStackView(arrangedSubviews: [bar, RichEvidenceView(blocks: blocks, contentBase: contentBase, webPage: webPage, openURL: openURL)])
    row.spacing = 10
    return row
  }

  private func details(summary: String, open: Bool, blocks: [RichBlock]) -> UIView {
    let inner = RichEvidenceView(blocks: blocks, contentBase: contentBase, webPage: webPage, openURL: openURL)
    inner.isHidden = !open
    var config = UIButton.Configuration.plain()
    config.title = summary
    config.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
    config.imagePadding = 6
    config.contentInsets = .zero
    config.baseForegroundColor = Palette.text
    let button = UIButton(configuration: config)
    button.contentHorizontalAlignment = .leading
    button.addAction(UIAction { [weak inner, weak button] _ in
      guard let inner else { return }
      inner.isHidden.toggle()
      button?.configuration?.image = UIImage(systemName: inner.isHidden ? "chevron.right" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
    }, for: .primaryActionTriggered)
    let column = UIStackView(arrangedSubviews: [button, inner])
    column.axis = .vertical
    column.spacing = 6
    return column
  }

  // MARK: Text

  private static func base(_ size: CGFloat, _ weight: UIFont.Weight = .regular, color: UIColor = Palette.text) -> [NSAttributedString.Key: Any] {
    [.font: UIFont.scaled(size, weight), .foregroundColor: color]
  }

  static func attributed(_ inlines: [RichInline], size: CGFloat, weight: UIFont.Weight = .regular) -> NSAttributedString {
    let out = NSMutableAttributedString()
    for inline in inlines {
      switch inline {
      case .text(let value, let format, let color, let background):
        var attributes = base(size, format.contains(.bold) ? .semibold : weight)
        if let color = color.flatMap(UIColor.init(hex:)) { attributes[.foregroundColor] = color }
        if let background = background.flatMap(UIColor.init(hex:)) { attributes[.backgroundColor] = background.withAlphaComponent(0.35) }
        if format.contains(.code) { attributes[.font] = UIFont.scaled(size - 1.5, .regular, .monospaced); attributes[.backgroundColor] = Palette.surface }
        if format.contains(.italic), let font = attributes[.font] as? UIFont, let italic = font.fontDescriptor.withSymbolicTraits([.traitItalic, font.fontDescriptor.symbolicTraits]) {
          attributes[.font] = UIFont(descriptor: italic, size: 0)
        }
        if format.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if format.contains(.strikethrough) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        if format.contains(.highlight) { attributes[.backgroundColor] = UIColor.systemYellow.withAlphaComponent(0.3) }
        if format.contains(.superscriptText) { attributes[.baselineOffset] = size * 0.35 }
        if format.contains(.subscriptText) { attributes[.baselineOffset] = -size * 0.2 }
        out.append(NSAttributedString(string: value, attributes: attributes))
      case .link(let url, let children):
        let linked = NSMutableAttributedString(attributedString: attributed(children, size: size, weight: weight))
        linked.addAttribute(.link, value: url, range: NSRange(location: 0, length: linked.length))
        out.append(linked)
      case .lineBreak:
        out.append(NSAttributedString(string: "\n", attributes: base(size, weight)))
      case .ref(let id):
        var attributes = base(size, .medium, color: Palette.accent)
        attributes[.link] = Cloud.origin.appending(path: "a/\(id)")
        out.append(NSAttributedString(string: "↗ \(id)", attributes: attributes))
      }
    }
    return out
  }

  static func attributed(_ list: RichList, depth: Int) -> NSAttributedString {
    let out = NSMutableAttributedString()
    for (index, item) in list.items.enumerated() {
      let marker = switch list.kind {
      case .bullet: "•"
      case .number: "\(list.start + index)."
      case .check: item.checked == true ? "☑︎" : "☐"
      }
      let style = NSMutableParagraphStyle()
      style.headIndent = CGFloat(depth + 1) * 18
      style.firstLineHeadIndent = CGFloat(depth) * 18
      style.paragraphSpacing = 4
      let line = NSMutableAttributedString(string: "\(marker) ", attributes: base(15, color: Palette.textSecondary))
      line.append(attributed(item.inlines, size: 15))
      line.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: line.length))
      if out.length > 0 { out.append(NSAttributedString(string: "\n")) }
      out.append(line)
      for child in item.children {
        out.append(NSAttributedString(string: "\n"))
        out.append(attributed(child, depth: depth + 1))
      }
    }
    return out
  }

  private static func alertColor(_ kind: String) -> UIColor {
    switch kind {
    case "warning": .systemOrange
    case "caution": .systemRed
    case "tip": Palette.live
    case "important": .systemPurple
    default: Palette.accent
    }
  }
}

private extension UIColor {
  /// A `#rgb`, `#rrggbb` or `#rrggbbaa` colour.
  convenience init?(hex: String) {
    var text = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
    guard text.count == 6 || text.count == 8, let value = UInt64(text, radix: 16) else { return nil }
    let alpha = text.count == 8 ? CGFloat(value & 0xFF) / 255 : 1
    let rgb = text.count == 8 ? value >> 8 : value
    self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: alpha)
  }
}
