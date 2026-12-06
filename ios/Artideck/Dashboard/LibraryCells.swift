import ArtideckKit
import UIKit

final class LibraryRowCell: UICollectionViewCell {
  static let height: CGFloat = 64
  private let tile = UIView()
  private let glyph = UIImageView()
  private let title = UILabel()
  private let meta = UILabel()
  private let badge = PaddedLabel()
  private let separator = UIView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    tile.layer.cornerRadius = 9
    tile.layer.cornerCurve = .continuous
    glyph.contentMode = .center
    glyph.translatesAutoresizingMaskIntoConstraints = false
    tile.addSubview(glyph)
    title.font = .systemFont(ofSize: 17)
    title.textColor = Palette.text
    meta.font = .systemFont(ofSize: 13)
    meta.textColor = Palette.textTertiary
    badge.font = .systemFont(ofSize: 12, weight: .medium)
    badge.layer.cornerRadius = 10
    badge.layer.masksToBounds = true
    badge.setContentHuggingPriority(.required, for: .horizontal)
    badge.setContentCompressionResistancePriority(.required, for: .horizontal)
    separator.backgroundColor = Palette.separator
    let text = UIStackView(arrangedSubviews: [title, meta])
    text.axis = .vertical
    text.spacing = 2
    let row = UIStackView(arrangedSubviews: [tile, text, badge])
    row.alignment = .center
    row.spacing = 12
    for view in [row, separator] {
      view.translatesAutoresizingMaskIntoConstraints = false
      contentView.addSubview(view)
    }
    NSLayoutConstraint.activate([
      tile.widthAnchor.constraint(equalToConstant: 32),
      tile.heightAnchor.constraint(equalToConstant: 32),
      glyph.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
      glyph.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
      badge.heightAnchor.constraint(equalToConstant: 20),
      row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
      row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
      row.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      separator.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 64),
      separator.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
      separator.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
      separator.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ item: ArtideckKit.LibraryItem) {
    let kind = ArtifactKind.name(item.type)
    paint(symbol: ArtifactKind.symbol(item.type), tint: Palette.textSecondary, background: Palette.surface)
    title.text = item.displayTitle(typeName: kind)
    meta.attributedText = Self.meta(project: item.project, kind: kind, when: ArtifactKind.when(item.updatedAt))
    badge.isHidden = item.published && item.waiting == 0
    if !item.published {
      badge.text = String(localized: "dashboard.unpublished")
      badge.textColor = Palette.textSecondary
      badge.backgroundColor = .tertiarySystemFill
    } else if item.waiting > 0 {
      badge.text = item.waiting.formatted()
      badge.textColor = .white
      badge.backgroundColor = Palette.accent
    }
    accessibilityIdentifier = "library.row.\(item.id)"
  }

  func show(link: ArtifactLink) {
    paint(symbol: "arrow.up.right", tint: .white, background: Palette.accent)
    title.text = String(localized: "dashboard.openLink")
    meta.attributedText = NSAttributedString(
      string: link.webURL.absoluteString.replacingOccurrences(of: "https://", with: ""),
      attributes: [.font: UIFont.monospacedSystemFont(ofSize: 12, weight: .regular), .foregroundColor: Palette.textTertiary]
    )
    badge.isHidden = true
    accessibilityIdentifier = "library.openLink"
  }

  private func paint(symbol: String, tint: UIColor, background: UIColor) {
    glyph.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
    glyph.tintColor = tint
    tile.backgroundColor = background
  }

  static func meta(project: String?, kind: String, when: String?) -> NSAttributedString {
    let result = NSMutableAttributedString()
    let plain: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: Palette.textTertiary]
    if let project {
      result.append(NSAttributedString(
        string: ArtifactKind.repository(project),
        attributes: [.font: UIFont.monospacedSystemFont(ofSize: 12, weight: .regular), .foregroundColor: Palette.textTertiary]
      ))
      result.append(NSAttributedString(string: " · ", attributes: plain))
    }
    result.append(NSAttributedString(string: [kind, when].compactMap { $0 }.joined(separator: " · "), attributes: plain))
    return result
  }
}

final class WaitingCardCell: UICollectionViewCell {
  private let tile = UIView()
  private let glyph = UIImageView()
  private let count = PaddedLabel()
  private let title = UILabel()
  private let meta = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    contentView.backgroundColor = Palette.surface
    contentView.layer.cornerRadius = 14
    contentView.layer.cornerCurve = .continuous
    tile.backgroundColor = Palette.background
    tile.layer.cornerRadius = 9
    tile.layer.cornerCurve = .continuous
    glyph.tintColor = Palette.textSecondary
    glyph.translatesAutoresizingMaskIntoConstraints = false
    tile.addSubview(glyph)
    count.font = .systemFont(ofSize: 13, weight: .semibold)
    count.textColor = .white
    count.backgroundColor = Palette.accent
    count.layer.cornerRadius = 12
    count.layer.masksToBounds = true
    title.font = .systemFont(ofSize: 17)
    title.textColor = Palette.text
    title.numberOfLines = 2
    meta.font = .systemFont(ofSize: 13)
    meta.textColor = Palette.textTertiary
    let top = UIStackView(arrangedSubviews: [tile, UIView(), count])
    top.alignment = .center
    let stack = UIStackView(arrangedSubviews: [top, title, UIView(), meta])
    stack.axis = .vertical
    stack.spacing = 10
    stack.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(stack)
    NSLayoutConstraint.activate([
      tile.widthAnchor.constraint(equalToConstant: 32),
      tile.heightAnchor.constraint(equalToConstant: 32),
      glyph.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
      glyph.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
      count.heightAnchor.constraint(equalToConstant: 24),
      stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
      stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
      stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
      stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ item: ArtideckKit.LibraryItem) {
    let kind = ArtifactKind.name(item.type)
    glyph.image = UIImage(systemName: ArtifactKind.symbol(item.type), withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
    count.text = item.waiting.formatted()
    title.text = item.displayTitle(typeName: kind)
    meta.attributedText = LibraryRowCell.meta(project: item.project, kind: kind, when: ArtifactKind.when(item.updatedAt))
    accessibilityIdentifier = "library.waiting.\(item.id)"
  }
}

final class SkeletonRowCell: UICollectionViewCell {
  override init(frame: CGRect) {
    super.init(frame: frame)
    let tile = Self.bar(radius: 9)
    let first = Self.bar(radius: 4)
    let second = Self.bar(radius: 4)
    for view in [tile, first, second] { contentView.addSubview(view) }
    NSLayoutConstraint.activate([
      tile.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
      tile.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      tile.widthAnchor.constraint(equalToConstant: 32),
      tile.heightAnchor.constraint(equalToConstant: 32),
      first.leadingAnchor.constraint(equalTo: tile.trailingAnchor, constant: 12),
      first.topAnchor.constraint(equalTo: tile.topAnchor, constant: 2),
      first.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.55),
      first.heightAnchor.constraint(equalToConstant: 12),
      second.leadingAnchor.constraint(equalTo: first.leadingAnchor),
      second.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -2),
      second.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.35),
      second.heightAnchor.constraint(equalToConstant: 9),
    ])
  }

  required init?(coder: NSCoder) { nil }

  private static func bar(radius: CGFloat) -> UIView {
    let view = UIView()
    view.backgroundColor = Palette.surface
    view.layer.cornerRadius = radius
    view.translatesAutoresizingMaskIntoConstraints = false
    return view
  }
}

final class LibraryHeader: UICollectionReusableView {
  private let title = UILabel()
  private let count = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    title.font = .systemFont(ofSize: 13, weight: .semibold)
    title.textColor = Palette.textSecondary
    count.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    count.textColor = Palette.textTertiary
    let row = UIStackView(arrangedSubviews: [title, UIView(), count])
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
      row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
      row.topAnchor.constraint(equalTo: topAnchor, constant: 18),
      row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(title: String, count: Int?) {
    self.title.text = title
    self.count.text = count?.formatted()
  }
}

final class PaddedLabel: UILabel {
  override var intrinsicContentSize: CGSize {
    let size = super.intrinsicContentSize
    return CGSize(width: size.width + 18, height: size.height)
  }

  override func drawText(in rect: CGRect) {
    super.drawText(in: rect.insetBy(dx: 9, dy: 0))
  }
}
