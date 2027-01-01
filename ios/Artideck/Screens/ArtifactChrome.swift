import ArtideckKit
import UIKit

final class DocumentHeader: UIView {
  init(symbol: String, kind: String, meta: String) {
    super.init(frame: .zero)
    let icon = UIImageView(image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)))
    icon.tintColor = Palette.textSecondary
    let kindLabel = UILabel()
    kindLabel.text = kind
    kindLabel.font = .scaled(13)
    kindLabel.adjustsFontForContentSizeCategory = true
    kindLabel.textColor = Palette.textSecondary
    let metaLabel = UILabel()
    metaLabel.text = meta
    metaLabel.font = .scaled(13)
    metaLabel.adjustsFontForContentSizeCategory = true
    metaLabel.textColor = Palette.textTertiary
    metaLabel.accessibilityIdentifier = "document.meta"
    let row = UIStackView(arrangedSubviews: [icon, kindLabel, metaLabel])
    row.spacing = 6
    row.alignment = .center
    row.setCustomSpacing(10, after: kindLabel)
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      row.topAnchor.constraint(equalTo: topAnchor, constant: 8),
      row.bottomAnchor.constraint(equalTo: bottomAnchor),
      row.leadingAnchor.constraint(equalTo: leadingAnchor),
      row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
    ])
  }

  required init?(coder: NSCoder) { nil }
}

enum ArtifactMeta {
  static func text(for artifact: Artifact) -> String {
    var parts: [String] = []
    if let version = artifact.version { parts.append("v\(version)") }
    if let date = date(artifact.updatedAt) {
      parts.append(RelativeDateTimeFormatter().localizedString(for: date, relativeTo: .now))
    }
    return parts.joined(separator: " · ")
  }

  static func date(_ text: String) -> Date? {
    (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
  }
}
@MainActor
enum ArtifactMenu {
  static func make(link: ArtifactLink, share: (() -> Void)? = nil) -> UIMenu {
    let shareAction = share.map { share in
      UIAction(title: String(localized: "artifact.share"), image: UIImage(systemName: "square.and.arrow.up")) { _ in share() }
    }
    return UIMenu(options: .displayInline, children: (shareAction.map { [$0] } ?? []) + [
      UIAction(title: String(localized: "access.openInSafari"), image: UIImage(systemName: "safari")) { _ in
        UIApplication.shared.open(link.webURL)
      },
      UIAction(title: String(localized: "artifact.copyLink"), image: UIImage(systemName: "link")) { _ in
        UIPasteboard.general.url = link.webURL
      },
    ])
  }
}
