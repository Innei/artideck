import ArtideckKit
import WebKit

@MainActor
final class WebSessions {
  static let shared = WebSessions()

  let dataStore = WKWebsiteDataStore.nonPersistent()
  private var minted: (token: String, expiresAt: Date)?
  private var pending: Task<Void, Never>?

  func prepare(for session: AppSession) async {
    guard let account = session.account else { return }
    if let minted, minted.token == account.token, minted.expiresAt.timeIntervalSinceNow > 600 { return }
    if let pending { return await pending.value }
    let task = Task {
      defer { pending = nil }
      guard let web = try? await session.client.webSession(), let cookie = web.cookie(for: Cloud.origin) else { return }
      await dataStore.httpCookieStore.setCookie(cookie)
      minted = (account.token, web.expiresAt)
    }
    pending = task
    await task.value
  }

  func clear() {
    minted = nil
    pending?.cancel()
    pending = nil
    dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
  }
}
