@testable import ArtideckKit
import Foundation
import Testing

struct WebSessionTests {
  @Test func mintsABrowserSessionWithTheAppToken() async throws {
    let transport = StubTransport(status: 200, json: #"{"token":"s_web","expiresAt":"2026-12-06T08:00:00.000Z"}"#)
    let client = CloudClient(transport: transport, token: { "tok_123" })
    let session = try await client.webSession()

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.absoluteString == "https://artideck.dev/auth/app/web-session")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok_123")
    #expect(session.token == "s_web")
    #expect(session.expiresAt == Date(timeIntervalSince1970: 1_796_544_000))
    #expect(session.cookie(for: URL(string: "https://artideck.dev")!)?.name == "__Host-ryugi_session")
  }

  @Test func theCookieIsHostOnlyAndSecure() throws {
    let session = WebSession(token: "s_web", expiresAt: Date(timeIntervalSince1970: 1_796_544_000))
    let cookie = try #require(session.cookie(for: URL(string: "https://artideck.dev")!))
    #expect(cookie.value == "s_web")
    #expect(cookie.domain == "artideck.dev")
    #expect(cookie.path == "/")
    #expect(cookie.isSecure)
    #expect(cookie.isHTTPOnly)
    #expect(cookie.expiresDate == session.expiresAt)
  }

  @Test func signedOutThereIsNoSessionToMint() async {
    let transport = StubTransport(status: 200, json: "{}")
    let client = CloudClient(transport: transport, token: { nil })
    await #expect(throws: CloudError.signInRequired) { try await client.webSession() }
    #expect(transport.requests.isEmpty)
  }

  @Test func aRevokedTokenAsksToSignInAgain() async {
    let transport = StubTransport(status: 401, json: #"{"code":"sign_in_required"}"#)
    let client = CloudClient(transport: transport, token: { "tok_old" })
    await #expect(throws: CloudError.signInRequired) { try await client.webSession() }
  }
}
