@testable import ArtideckKit
import Foundation
import Testing

struct RelayTicketTests {
  @Test func tradesTheAppTokenForADocumentTicket() async throws {
    let transport = StubTransport(status: 200, json: #"{"ticket":"abc.def"}"#)
    let client = CloudClient(transport: transport, token: { "tok_123" })
    #expect(try await client.relayTicket(for: "d1") == "abc.def")
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.absoluteString == "https://artideck.dev/api/relay/a/d1/ticket")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok_123")
  }

  @Test func theViewerURLCarriesNoToken() {
    let url = Relay.viewerURL(for: ArtifactLink(id: "d 1"), origin: URL(string: "https://artideck.dev")!)
    #expect(url.absoluteString == "wss://artideck.dev/api/relay/a/d%201?reject=close")
  }
}
