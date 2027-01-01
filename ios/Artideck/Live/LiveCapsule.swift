import ArtideckKit
import UIKit

@MainActor
final class LiveCapsule {
  let item: UIBarButtonItem
  var onReconnect: (() -> Void)?
  private let button = UIButton(type: .system)
  private let link: ArtifactLink
  private let published: Bool
  private let share: (() -> Void)?

  init(link: ArtifactLink, published: Bool = true, share: (() -> Void)? = nil) {
    self.link = link
    self.published = published
    self.share = share
    button.showsMenuAsPrimaryAction = true
    button.accessibilityIdentifier = "live.capsule"
    button.maximumContentSizeCategory = TypeRange.chrome
    button.followsTextSize()
    item = UIBarButtonItem(customView: button)
    show(.connecting)
  }

  func show(_ status: LiveStatus) {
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
    var actions = ArtifactMenu.make(link: link, share: share).children
    if Self.canReconnect(status) {
      let reconnect = UIAction(title: String(localized: "live.reconnect"), image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
        self?.onReconnect?()
      }
      actions.insert(reconnect, at: 0)
    }
    button.menu = UIMenu(title: Self.detail(status, published: published) ?? "", children: actions)
  }

  /// What the status means, as the capsule's menu and a document's status pill say it.
  static func detail(_ status: LiveStatus, published: Bool) -> String? {
    published ? detail(status) : unpublishedDetail(status)
  }

  private static func title(_ status: LiveStatus) -> String {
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

  private static func detail(_ status: LiveStatus) -> String? {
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

  private static func unpublishedDetail(_ status: LiveStatus) -> String? {
    switch status {
    case .offline: String(localized: "document.unpublished.offline")
    case .readOnly: String(localized: "document.unpublished.unavailable")
    default: detail(status)
    }
  }

  static func canReconnect(_ status: LiveStatus) -> Bool {
    switch status {
    case .offline, .refused: true
    default: false
    }
  }

  private static func dot(_ status: LiveStatus) -> UIColor {
    switch status {
    case .editing: Palette.live
    case .readOnly, .refused: .systemOrange
    case .connecting, .offline: Palette.textTertiary
    }
  }
}
