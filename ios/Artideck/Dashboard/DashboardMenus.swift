import ArtideckKit
import UIKit

@MainActor
enum DashboardMenus {
  static func spaceItem(store: LibraryStore, login: String?) -> UIBarButtonItem? {
    guard let current = store.space else { return nil }
    let actions = store.spaces.map { space in
      UIAction(
        title: name(of: space, login: login),
        image: UIImage(systemName: space.kind == .personal ? "person.crop.circle" : "person.2"),
        state: space.id == current.id ? .on : .off
      ) { _ in
        guard space.id != store.space?.id else { return }
        Task { await store.select(space: space.id) }
      }
    }
    var config = UIButton.Configuration.plain()
    config.attributedTitle = spaceTitle(name(of: current, login: login))
    config.image = UIImage(
      systemName: current.kind == .personal ? "person.crop.circle.fill" : "person.2.circle.fill",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
    )
    config.imagePadding = 6
    config.baseForegroundColor = Palette.text
    let button = UIButton(configuration: config)
    button.menu = UIMenu(children: actions)
    button.showsMenuAsPrimaryAction = true
    button.accessibilityIdentifier = "library.space"
    return UIBarButtonItem(customView: button)
  }

  private static func spaceTitle(_ name: String) -> AttributedString {
    var title = AttributedString(name + " ")
    title.font = .scaled(15, .semibold)
    let chevron = NSTextAttachment(image: UIImage(
      systemName: "chevron.down",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
    )!.withTintColor(Palette.textSecondary, renderingMode: .alwaysOriginal))
    title.append(AttributedString(NSAttributedString(attachment: chevron)))
    return title
  }

  static func name(of space: Space, login: String?) -> String {
    if space.kind == .personal { return login ?? String(localized: "dashboard.personal") }
    return space.name ?? space.slug ?? space.id
  }

  static func accountItem(session: AppSession) -> UIBarButtonItem {
    let cloud = UIAction(title: String(localized: "dashboard.openCloud"), image: UIImage(systemName: "safari")) { _ in
      UIApplication.shared.open(Cloud.origin)
    }
    let signOut = UIAction(
      title: String(localized: "account.signOut"),
      image: UIImage(systemName: "rectangle.portrait.and.arrow.right"),
      attributes: .destructive
    ) { _ in
      Task { await session.signOut() }
    }
    let title = session.account.map { String(localized: "dashboard.signedIn \($0.login)") } ?? ""
    let item = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: UIMenu(title: title, children: [cloud, signOut]))
    item.accessibilityIdentifier = "library.account"
    return item
  }

  static func itemMenu(link: ArtifactLink, share: @escaping () -> Void) -> UIMenu {
    UIMenu(children: [
      UIAction(title: String(localized: "artifact.share"), image: UIImage(systemName: "square.and.arrow.up")) { _ in share() },
      UIAction(title: String(localized: "artifact.copyLink"), image: UIImage(systemName: "link")) { _ in
        UIPasteboard.general.url = link.webURL
      },
    ])
  }

  static func failure(_ error: CloudError, retry: @escaping () -> Void) -> UIContentUnavailableConfiguration {
    var config = UIContentUnavailableConfiguration.empty()
    config.image = UIImage(systemName: error == .offline ? "wifi.slash" : "exclamationmark.triangle")
    config.text = String(localized: "dashboard.failed.title")
    config.secondaryText = error == .offline ? String(localized: "access.offline.body") : String(localized: "access.failed.body")
    var button = UIButton.Configuration.filled()
    button.title = String(localized: "access.retry")
    button.baseBackgroundColor = Palette.text
    button.baseForegroundColor = Palette.background
    button.cornerStyle = .capsule
    config.button = button
    config.buttonProperties.primaryAction = UIAction { _ in retry() }
    // The body offers Safari when Cloud answered with an error, as the opener's failed page does.
    if error != .offline {
      var safari = UIButton.Configuration.plain()
      safari.title = String(localized: "access.openInSafari")
      safari.baseForegroundColor = Palette.text
      config.secondaryButton = safari
      config.secondaryButtonProperties.primaryAction = UIAction { _ in UIApplication.shared.open(Cloud.origin) }
    }
    return config
  }

  /// Nothing to list. When the space left unpublished artifacts out, it says so instead of promising them.
  static func empty(hiddenUnpublished: Int, team: Bool) -> UIContentUnavailableConfiguration {
    var config = UIContentUnavailableConfiguration.empty()
    config.image = UIImage(systemName: "square.stack")
    if hiddenUnpublished > 0 {
      config.text = String(localized: "dashboard.publishedOnly.title")
      config.secondaryText = String(localized: team ? "dashboard.publishedOnly.team" : "dashboard.publishedOnly.plan")
    } else {
      config.text = String(localized: "dashboard.empty.title")
      config.secondaryText = String(localized: "dashboard.empty.body")
    }
    return config
  }

  static func emptyProject(showAll: @escaping () -> Void) -> UIContentUnavailableConfiguration {
    var config = UIContentUnavailableConfiguration.empty()
    config.image = UIImage(systemName: "line.3.horizontal.decrease.circle")
    config.text = String(localized: "dashboard.emptyProject.title")
    var button = UIButton.Configuration.filled()
    button.title = String(localized: "dashboard.showAllProjects")
    button.baseBackgroundColor = Palette.text
    button.baseForegroundColor = Palette.background
    button.cornerStyle = .capsule
    config.button = button
    config.buttonProperties.primaryAction = UIAction { _ in showAll() }
    return config
  }

  static func noResults(_ query: String) -> UIContentUnavailableConfiguration {
    var config = UIContentUnavailableConfiguration.search()
    config.text = String(localized: "dashboard.noResults \(query.trimmingCharacters(in: .whitespacesAndNewlines))")
    config.secondaryText = nil
    return config
  }
}
