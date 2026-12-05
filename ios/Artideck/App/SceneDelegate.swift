import ArtideckKit
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  private var opener: Opener?

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    guard let windowScene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: windowScene)
    let navigation = UINavigationController()
    let opener = Opener(navigation: navigation)
    navigation.viewControllers = [ColdLaunchViewController(onLink: { [weak opener] in opener?.open($0) })]
    window.rootViewController = navigation
    window.makeKeyAndVisible()
    self.window = window
    self.opener = opener
    let urls = connectionOptions.userActivities.compactMap(\.webpageURL) + connectionOptions.urlContexts.map(\.url)
    if let link = urls.lazy.compactMap(ArtifactLink.init(url:)).first { opener.open(link) }
    #if DEBUG
    if let fixture = ProcessInfo.processInfo.environment["ARTIDECK_FIXTURE"] { opener.openFixture(at: fixture) }
    #endif
  }

  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    guard let url = userActivity.webpageURL, let link = ArtifactLink(url: url) else { return }
    opener?.open(link)
  }

  func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    guard let link = contexts.lazy.compactMap({ ArtifactLink(url: $0.url) }).first else { return }
    opener?.open(link)
  }
}
