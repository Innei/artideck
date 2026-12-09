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
    title.font = .scaled(17)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = Palette.text
    meta.font = .scaled(13)
    meta.adjustsFontForContentSizeCategory = true
    meta.textColor = Palette.textTertiary
    badge.font = .scaled(12, .medium)
    badge.adjustsFontForContentSizeCategory = true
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
      row.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 10),
      contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: Self.height),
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
    badge.isHidden = item.published
    badge.text = String(localized: "dashboard.unpublished")
    badge.textColor = Palette.textSecondary
    badge.backgroundColor = .tertiarySystemFill
    accessibilityIdentifier = "library.row.\(item.id)"
  }

  func show(link: ArtifactLink) {
    paint(symbol: "arrow.up.right", tint: .white, background: Palette.accent)
    title.text = String(localized: "dashboard.openLink")
    meta.attributedText = NSAttributedString(
      string: link.webURL.absoluteString.replacingOccurrences(of: "https://", with: ""),
      attributes: [.font: UIFont.scaled(12, .regular, .monospaced), .foregroundColor: Palette.textTertiary]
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
    let plain: [NSAttributedString.Key: Any] = [.font: UIFont.scaled(13), .foregroundColor: Palette.textTertiary]
    if let project {
      result.append(NSAttributedString(
        string: ArtifactKind.repository(project),
        attributes: [.font: UIFont.scaled(12, .regular, .monospaced), .foregroundColor: Palette.textTertiary]
      ))
      result.append(NSAttributedString(string: " · ", attributes: plain))
    }
    result.append(NSAttributedString(string: [kind, when].compactMap { $0 }.joined(separator: " · "), attributes: plain))
    return result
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
    title.font = .scaled(13, .semibold)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = Palette.textSecondary
    count.font = .scaled(13, .medium, .digits)
    count.adjustsFontForContentSizeCategory = true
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
