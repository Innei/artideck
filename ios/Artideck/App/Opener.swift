import ArtideckKit
import UIKit

@MainActor
final class Opener {
  private let navigation: UINavigationController
  private let session: AppSession
  private var current: Task<Void, Never>?
  private var base: [UIViewController] = []
  private weak var waiting: LoadingViewController?

  init(navigation: UINavigationController, session: AppSession = .shared) {
    self.navigation = navigation
    self.session = session
  }

  func open(_ link: ArtifactLink, above origin: UIViewController? = nil) {
    current?.cancel()
    if navigation.presentedViewController != nil { navigation.dismiss(animated: false) }
    base = origin.flatMap { origin in navigation.viewControllers.firstIndex(of: origin).map { Array(navigation.viewControllers[...$0]) } }
      ?? Array(navigation.viewControllers.prefix(1))
    showLoading(replacing: true)
    current = Task { await load(link, afterSignIn: false) }
  }

  func follow(_ url: URL, from origin: UIViewController) {
    if let link = ArtifactLink(url: url) {
      open(link, above: origin)
    } else {
      UIApplication.shared.open(url)
    }
  }

  #if DEBUG
  func openFixture(at path: String) {
    guard let data = FileManager.default.contents(atPath: path),
      let artifact = try? JSONDecoder().decode(Artifact.self, from: data),
      let link = ArtifactLink(url: Cloud.origin.appending(path: "a/fixture00000000000000"))
    else { return }
    base = Array(navigation.viewControllers.prefix(1))
    show(screen(for: artifact, link: link))
  }
  #endif

  private func load(_ link: ArtifactLink, afterSignIn: Bool) async {
    async let web: Void = WebSessions.shared.prepare(for: session)
    let client = session.client
    let outcome = await OpeningRouter.load(
      { () async throws(CloudError) in try await client.artifact(link) },
      signedIn: session.account != nil,
      stillSignedIn: { () async throws(CloudError) in try await client.checkSignIn() }
    )
    await web
    guard !Task.isCancelled else { return }
    if let waiting, waiting.appeared, !navigation.viewControllers.contains(waiting) { return }
    let step = OpeningRouter.step(after: outcome.map(\.type), signedIn: session.account != nil, afterSignIn: afterSignIn)
    switch (step, outcome) {
    case (.open, .success(let artifact)):
      show(screen(for: artifact, link: link))
    case (.signIn, _):
      if case .failure(.signInRequired) = outcome { session.forget() }
      show(signInPage(link))
    case (.unavailable, _):
      show(page(.unavailable, link))
    case (.expired, _):
      show(page(.expired, link))
    case (.offline, _):
      show(page(.offline, link))
    default:
      show(page(.failed, link))
    }
  }

  private func screen(for artifact: Artifact, link: ArtifactLink) -> UIViewController {
    switch OpeningRouter.screen(for: artifact.type, published: artifact.published) {
    case .document:
      DocumentViewController(artifact: artifact, link: link) { [weak self] url, origin in self?.follow(url, from: origin) }
    case .verify:
      VerifyViewController(artifact: artifact, link: link) { [weak self] url, origin in self?.follow(url, from: origin) }
    case .artboard:
      ArtboardViewController(artifact: artifact, link: link) { [weak self] url, origin in self?.follow(url, from: origin) }
        ?? WebContentViewController(artifact: artifact, link: link, dataStore: WebSessions.shared.dataStore) { [weak self] url, origin in self?.follow(url, from: origin) }
    case .web:
      WebContentViewController(artifact: artifact, link: link, dataStore: WebSessions.shared.dataStore) { [weak self] url, origin in self?.follow(url, from: origin) }
    }
  }

  private func signInPage(_ link: ArtifactLink) -> UIViewController {
    var page: MessageViewController!
    page = MessageViewController(MessageContent(
      symbol: "lock",
      title: String(localized: "access.signIn.title"),
      body: String(localized: "access.signIn.body"),
      detail: Self.shortAddress(link),
      primary: MessageAction(title: String(localized: "access.signIn.continue")) { [weak self] in
        guard let self, let window = page.view.window else { return }
        page.busy = true
        Task {
          do {
            try await self.session.signIn(from: window)
            self.showLoading()
            await self.load(link, afterSignIn: true)
          } catch {
            page.busy = false
          }
        }
      },
      secondary: safari(link)
    ))
    return page
  }

  private enum Problem { case unavailable, expired, offline, failed }

  private func page(_ problem: Problem, _ link: ArtifactLink) -> UIViewController {
    let retry = MessageAction(title: String(localized: "access.retry")) { [weak self] in self?.open(link) }
    let content: MessageContent
    switch problem {
    case .unavailable:
      content = MessageContent(
        symbol: "lock",
        title: String(localized: "access.unavailable.title"),
        body: String(localized: "access.unavailable.body \(session.account.map { "@\($0.login)" } ?? "")"),
        detail: Self.shortAddress(link),
        primary: safari(link)
      )
    case .expired:
      content = MessageContent(
        symbol: "clock",
        title: String(localized: "access.expired.title"),
        body: String(localized: "access.expired.body"),
        detail: Self.shortAddress(link)
      )
    case .offline:
      content = MessageContent(symbol: "wifi.slash", title: String(localized: "access.offline.title"), body: String(localized: "access.offline.body"), primary: retry)
    case .failed:
      content = MessageContent(symbol: "exclamationmark.triangle", title: String(localized: "access.failed.title"), body: String(localized: "access.failed.body"), primary: retry, secondary: safari(link))
    }
    return MessageViewController(content)
  }

  private func safari(_ link: ArtifactLink) -> MessageAction {
    MessageAction(title: String(localized: "access.openInSafari")) {
      UIApplication.shared.open(link.webURL)
    }
  }

  private func showLoading(replacing: Bool = false) {
    let loading = LoadingViewController()
    waiting = loading
    show(loading, replacing: replacing)
  }

  private func show(_ controller: UIViewController, replacing: Bool = false) {
    let root = Array(navigation.viewControllers.prefix(1))
    let stack = base.isEmpty ? root : root + base.dropFirst()
    navigation.setViewControllers(stack + [controller], animated: replacing || navigation.viewControllers.count <= stack.count)
  }

  private static func shortAddress(_ link: ArtifactLink) -> String {
    "artideck.dev/a/\(link.id.prefix(12))…"
  }
}
