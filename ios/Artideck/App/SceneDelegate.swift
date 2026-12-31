import ArtideckKit
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  private var opener: Opener?
  private var navigation: UINavigationController?
  private var rootLogin: String??
  private let session = AppSession.shared
  private var textSizeChanges: NSObjectProtocol?

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    guard let windowScene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: windowScene)
    clampTextSize(in: windowScene)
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
    if let link = urls.lazy.compactMap { ArtifactLink(url: $0) }.first { opener.open(link) }
    #if DEBUG
    if let fixture = ProcessInfo.processInfo.environment["ARTIDECK_FIXTURE"] { opener.openFixture(at: fixture) }
    if let link = ProcessInfo.processInfo.environment["ARTIDECK_LINK"].flatMap(URL.init(string:)).flatMap({ ArtifactLink(url: $0) }) { opener.open(link) }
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

  private func clampTextSize(in scene: UIWindowScene) {
    Self.clamp(scene)
    textSizeChanges = NotificationCenter.default.addObserver(forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: .main) { [weak scene] _ in
      MainActor.assumeIsolated { scene.map(Self.clamp) }
    }
  }

  private static func clamp(_ scene: UIWindowScene) {
    scene.traitOverrides.preferredContentSizeCategory = TypeRange.clamp(UIApplication.shared.preferredContentSizeCategory)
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
