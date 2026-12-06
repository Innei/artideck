import ArtideckKit
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  private var opener: Opener?
  private var navigation: UINavigationController?
  private var rootLogin: String??
  private let session = AppSession.shared

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    guard let windowScene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: windowScene)
    let navigation = UINavigationController()
    navigation.navigationBar.prefersLargeTitles = true
    let opener = Opener(navigation: navigation)
    self.navigation = navigation
    self.opener = opener
    applyRoot()
    followAccount()
    window.rootViewController = navigation
    window.makeKeyAndVisible()
    self.window = window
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

  private func followAccount() {
    withObservationTracking {
      _ = session.account?.login
    } onChange: {
      Task { @MainActor [weak self] in
        self?.applyRoot()
        self?.followAccount()
      }
    }
  }

  private func applyRoot() {
    guard let navigation, let opener else { return }
    let login = session.account?.login
    if let rootLogin, rootLogin == login { return }
    rootLogin = .some(login)
    let root: UIViewController = if let login {
      DashboardViewController(login: login) { [weak opener] link, origin in opener?.open(link, above: origin) }
    } else {
      ColdLaunchViewController(onLink: { [weak opener] in opener?.open($0) })
    }
    var stack = navigation.viewControllers
    if stack.isEmpty { stack = [root] } else { stack[0] = root }
    navigation.setViewControllers(stack, animated: false)
  }
}
