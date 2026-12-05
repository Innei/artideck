import Foundation

public enum AppSignInError: Error, Equatable, Sendable {
  case unexpectedCallback
  case stateMismatch
}

public struct AppAccount: Codable, Equatable, Sendable {
  public let token: String
  public let login: String

  public init(token: String, login: String) {
    self.token = token
    self.login = login
  }
}

public protocol TokenStore: Sendable {
  func load() -> AppAccount?
  func save(_ account: AppAccount) throws
  func clear() throws
}

public struct AppSignIn: Sendable {
  public static let callbackPath = "/auth/app/callback"

  public let state: String
  public let pkce: PKCE

  public init() {
    self.init(state: randomURLSafe(bytes: 32), pkce: .make())
  }

  public init(state: String, pkce: PKCE) {
    self.state = state
    self.pkce = pkce
  }

  public var authorizeURL: URL {
    var parts = URLComponents(url: Cloud.origin, resolvingAgainstBaseURL: false)!
    parts.path = "/auth/app"
    parts.queryItems = [
      URLQueryItem(name: "state", value: state),
      URLQueryItem(name: "challenge", value: pkce.challenge),
    ]
    return parts.url!
  }

  public func code(from callback: URL) throws(AppSignInError) -> String {
    guard
      let parts = URLComponents(url: callback, resolvingAgainstBaseURL: false),
      parts.scheme == "https", parts.host == Cloud.host, parts.path == Self.callbackPath
    else { throw .unexpectedCallback }
    let value = { (name: String) in parts.queryItems?.first { $0.name == name }?.value }
    guard value("state") == state else { throw .stateMismatch }
    guard let code = value("code"), !code.isEmpty else { throw .unexpectedCallback }
    return code
  }
}

extension CloudClient {
  public func redeem(code: String, pkce: PKCE) async throws(CloudError) -> AppAccount {
    let body = try? JSONEncoder().encode(["code": code, "verifier": pkce.verifier])
    return try await send(request("/auth/app/token", method: "POST", body: body, authorized: false))
  }

  public func signOut() async throws(CloudError) {
    _ = try await exchange(request("/api/logout", method: "POST"))
  }
}
