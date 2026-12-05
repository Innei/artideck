@testable import ArtideckKit
import Foundation
import Testing

struct AppSignInTests {
  @Test func theChallengeIsTheServersSHA256OfTheVerifier() {
    let pkce = PKCE(verifier: "helper-verifier-0123456789-abcdefghijklmnopqrstuvwxyz")
    #expect(pkce.challenge == "S5te3OZl-x9US4fiwTLZOBvVWScQeDDQOGq2et2KBRM")
  }

  @Test func freshValuesFitWhatTheServerAccepts() {
    let pkce = PKCE.make()
    let signIn = AppSignIn()
    let urlSafe = { (text: String) in text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } }
    #expect(pkce.verifier.count == 43 && urlSafe(pkce.verifier))
    #expect(pkce.challenge.count == 43 && urlSafe(pkce.challenge))
    #expect((16...128).contains(signIn.state.count) && urlSafe(signIn.state))
    #expect(PKCE.make().verifier != pkce.verifier)
  }

  @Test func theAuthorizeAddressCarriesStateAndChallenge() throws {
    let signIn = AppSignIn(state: "state_state_state_1", pkce: PKCE(verifier: "helper-verifier-0123456789-abcdefghijklmnopqrstuvwxyz"))
    let parts = try #require(URLComponents(url: signIn.authorizeURL, resolvingAgainstBaseURL: false))
    #expect(parts.host == "artideck.dev")
    #expect(parts.path == "/auth/app")
    #expect(parts.queryItems?.first { $0.name == "state" }?.value == "state_state_state_1")
    #expect(parts.queryItems?.first { $0.name == "challenge" }?.value == "S5te3OZl-x9US4fiwTLZOBvVWScQeDDQOGq2et2KBRM")
  }

  @Test func theCallbackGivesTheCodeOnlyForThisSignIn() throws {
    let signIn = AppSignIn(state: "state_state_state_1", pkce: .make())
    #expect(try signIn.code(from: URL(string: "https://artideck.dev/auth/app/callback?state=state_state_state_1&code=abc")!) == "abc")
    #expect(throws: AppSignInError.stateMismatch) {
      try signIn.code(from: URL(string: "https://artideck.dev/auth/app/callback?state=someone_else_xxxx&code=abc")!)
    }
    #expect(throws: AppSignInError.unexpectedCallback) {
      try signIn.code(from: URL(string: "https://evil.example/auth/app/callback?state=state_state_state_1&code=abc")!)
    }
    #expect(throws: AppSignInError.unexpectedCallback) {
      try signIn.code(from: URL(string: "https://artideck.dev/auth/app/callback?state=state_state_state_1")!)
    }
  }

  @Test func redeemingSendsCodeAndVerifierAndReturnsTheAccount() async throws {
    let transport = StubTransport(status: 200, json: #"{"token":"rgi_app","login":"innei"}"#)
    let client = CloudClient(transport: transport, token: { nil })
    let pkce = PKCE(verifier: "dBjftJeZ4CVP-mJ92K9oPQ5W9rQtyIbu3ub2SpxQVqU")
    let account = try await client.redeem(code: "abc", pkce: pkce)
    #expect(account == AppAccount(token: "rgi_app", login: "innei"))
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/auth/app/token")
    let body = try JSONDecoder().decode([String: String].self, from: try #require(request.httpBody))
    #expect(body == ["code": "abc", "verifier": "dBjftJeZ4CVP-mJ92K9oPQ5W9rQtyIbu3ub2SpxQVqU"])
  }

  @Test func signingOutRevokesTheTokenOnTheServer() async throws {
    let transport = StubTransport(status: 204, json: "")
    let client = CloudClient(transport: transport, token: { "rgi_app" })
    try await client.signOut()
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/api/logout")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer rgi_app")
  }
}
