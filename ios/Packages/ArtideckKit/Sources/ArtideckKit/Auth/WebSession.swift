import Foundation

public struct WebSession: Equatable, Sendable, Decodable {
  public static let cookieName = "__Host-ryugi_session"

  public let token: String
  public let expiresAt: Date

  public init(token: String, expiresAt: Date) {
    self.token = token
    self.expiresAt = expiresAt
  }

  private enum Keys: String, CodingKey {
    case token, expiresAt
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    let stamp = try container.decode(String.self, forKey: .expiresAt)
    let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    guard let date = (try? fractional.parse(stamp)) ?? (try? Date.ISO8601FormatStyle().parse(stamp)) else {
      throw DecodingError.dataCorruptedError(forKey: .expiresAt, in: container, debugDescription: "not an ISO time")
    }
    self.init(token: try container.decode(String.self, forKey: .token), expiresAt: date)
  }

  public func cookie(for origin: URL) -> HTTPCookie? {
    guard let host = origin.host() else { return nil }
    return HTTPCookie(properties: [
      .name: Self.cookieName,
      .value: token,
      .domain: host,
      .path: "/",
      .secure: "TRUE",
      .expires: expiresAt,
      HTTPCookiePropertyKey("HttpOnly"): "TRUE",
    ])
  }
}

extension CloudClient {
  public func webSession() async throws(CloudError) -> WebSession {
    guard await token() != nil else { throw .signInRequired }
    return try await send(request("/auth/app/web-session", method: "POST"))
  }
}
