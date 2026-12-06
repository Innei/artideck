import ArtideckKit
import UIKit

@MainActor
final class LiveCapsule {
  let item: UIBarButtonItem
  var onReconnect: (() -> Void)?
  private let button = UIButton(type: .system)
  private let link: ArtifactLink
  private let published: Bool

  init(link: ArtifactLink, published: Bool = true) {
    self.link = link
    self.published = published
    button.showsMenuAsPrimaryAction = true
    button.accessibilityIdentifier = "live.capsule"
    button.maximumContentSizeCategory = TypeRange.chrome
    button.followsTextSize()
    item = UIBarButtonItem(customView: button)
    show(.connecting)
  }

  func show(_ status: DocumentLive.Status) {
    var config = UIButton.Configuration.plain()
    config.title = Self.title(status)
    config.image = UIImage(systemName: "circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 7))?
      .withTintColor(Self.dot(status), renderingMode: .alwaysOriginal)
    config.imagePadding = 6
    config.baseForegroundColor = Palette.text
    config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var attributes = attributes
      attributes.font = .scaled(15, .medium)
      return attributes
    }
    button.configuration = config
    var actions = ArtifactMenu.make(link: link).children
    if Self.canReconnect(status) {
      let reconnect = UIAction(title: String(localized: "live.reconnect"), image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
        self?.onReconnect?()
      }
      actions.insert(reconnect, at: 0)
    }
    button.menu = UIMenu(title: (published ? Self.detail(status) : Self.unpublishedDetail(status)) ?? "", children: actions)
  }

  private static func title(_ status: DocumentLive.Status) -> String {
    switch status {
    case .connecting: String(localized: "live.connecting")
    case .offline: String(localized: "live.offline")
    case .refused: String(localized: "live.refused")
    case .editing(let machine?): String(localized: "live.on \(machine)")
    case .editing(nil): String(localized: "live.on")
    case .readOnly(.updateApp): String(localized: "live.updateApp")
    case .readOnly: String(localized: "live.updateComputer")
    }
  }

  private static func detail(_ status: DocumentLive.Status) -> String? {
    switch status {
    case .readOnly(.updateApp): String(localized: "live.updateApp.detail")
    case .readOnly: String(localized: "live.updateComputer.detail")
    case .offline: String(localized: "live.offline.detail")
    case .refused(.full): String(localized: "live.refused.full")
    case .refused(.paused): String(localized: "live.refused.paused")
    case .refused(.subscription): String(localized: "live.refused.subscription")
    default: nil
    }
  }

  private static func unpublishedDetail(_ status: DocumentLive.Status) -> String? {
    switch status {
    case .offline: String(localized: "document.unpublished.offline")
    case .readOnly: String(localized: "document.unpublished.unavailable")
    default: detail(status)
    }
  }

  private static func canReconnect(_ status: DocumentLive.Status) -> Bool {
    switch status {
    case .offline, .refused: true
    default: false
    }
  }

  private static func dot(_ status: DocumentLive.Status) -> UIColor {
    switch status {
    case .editing: Palette.live
    case .readOnly, .refused: .systemOrange
    case .connecting, .offline: Palette.textTertiary
    }
  }
}
