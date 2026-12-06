@testable import ArtideckKit
import Foundation
import Testing

struct LibraryClientTests {
  private let listing = #"""
  {"login":"innei","profilePath":"/innei","vocabularies":{},"artifacts":[
    {"id":"0uy4BS7RShR94jJjyFc2g","url":"https://artideck.dev/a/0uy4BS7RShR94jJjyFc2g","type":"document","title":"iOS dashboard","project":"innei/ryugi-cloud","updatedAt":"2026-12-06T08:30:00.000Z","version":3,"visibility":"private","waiting":2,"modules":[]},
    {"id":"rrrTXBgtSIz3NwKG5aAPT","url":"https://artideck.dev/a/rrrTXBgtSIz3NwKG5aAPT?key=s3cr3t","type":"hologram","title":null,"project":null,"updatedAt":"2026-12-05T01:00:00.000Z","version":null,"visibility":"private"}
  ]}
  """#

  @Test func readsThePersonalLibraryWithoutASpace() async throws {
    let transport = StubTransport(status: 200, json: listing)
    let client = CloudClient(transport: transport, token: { "tok_1" })
    let items = try await client.library(space: nil)

    let request = try #require(transport.requests.first)
    #expect(request.url?.absoluteString == "https://artideck.dev/api/account/artifacts")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok_1")
    #expect(items.count == 2)
    #expect(items[0].id == "0uy4BS7RShR94jJjyFc2g")
    #expect(items[0].type == .document)
    #expect(items[0].title == "iOS dashboard")
    #expect(items[0].project == "innei/ryugi-cloud")
    #expect(items[0].version == 3)
    #expect(items[0].waiting == 2)
    #expect(items[0].published)
    #expect(items[0].link == ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g"))
  }

  @Test func anUnpublishedItemOfAnUnknownTypeKeepsWhatItHas() async throws {
    let client = CloudClient(transport: StubTransport(status: 200, json: listing), token: { "t" })
    let item = try await client.library(space: nil)[1]
    #expect(item.type == .other("hologram"))
    #expect(item.title == nil)
    #expect(item.project == nil)
    #expect(item.version == nil)
    #expect(item.published == false)
    #expect(item.waiting == 0)
    #expect(item.link == ArtifactLink(id: "rrrTXBgtSIz3NwKG5aAPT", key: "s3cr3t"))
  }

  @Test func anItemOpensByItsIdWhateverOriginServedIt() throws {
    let json = #"{"id":"0uy4BS7RShR94jJjyFc2g","url":"http://localhost:8787/a/0uy4BS7RShR94jJjyFc2g?key=k2","type":"document","title":"Local","project":null,"updatedAt":"2026-12-06T08:30:00.000Z","version":1}"#
    let item = try JSONDecoder().decode(LibraryItem.self, from: Data(json.utf8))
    #expect(item.link == ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g", key: "k2"))
  }

  @Test func aTeamLibraryAsksForItsSpace() async throws {
    let transport = StubTransport(status: 200, json: #"{"artifacts":[]}"#)
    let client = CloudClient(transport: transport, token: { "t" })
    #expect(try await client.library(space: "team-acme").isEmpty)
    #expect(transport.requests.first?.url?.absoluteString == "https://artideck.dev/api/account/artifacts?space=team-acme")
  }

  @Test func readsTheSpaces() async throws {
    let json = #"{"spaces":[{"id":"u1","kind":"personal","slug":null,"name":null,"role":"owner","members":1,"plan":"free"},{"id":"team-acme","kind":"team","slug":"acme","name":"Acme","role":"member","members":4,"plan":"team"}]}"#
    let transport = StubTransport(status: 200, json: json)
    let client = CloudClient(transport: transport, token: { "t" })
    let spaces = try await client.spaces()

    #expect(transport.requests.first?.url?.absoluteString == "https://artideck.dev/api/account/spaces")
    #expect(spaces.map(\.id) == ["u1", "team-acme"])
    #expect(spaces[0].kind == .personal)
    #expect(spaces[0].name == nil)
    #expect(spaces[0].paid == false)
    #expect(spaces[1].kind == .team)
    #expect(spaces[1].name == "Acme")
    #expect(spaces[1].slug == "acme")
    #expect(spaces[1].paid)
  }

  @Test(arguments: [("free", false), ("pro", true), ("max", true), ("team", true), ("platinum", false)])
  func onlyKnownPaidPlansCountAsPaid(plan: String, paid: Bool) async throws {
    let json = #"{"spaces":[{"id":"u1","kind":"personal","slug":null,"name":null,"role":"owner","plan":"\#(plan)"}]}"#
    let client = CloudClient(transport: StubTransport(status: 200, json: json), token: { "t" })
    #expect(try await client.spaces()[0].paid == paid)
  }

  @Test func aRevokedTokenAsksToSignInAgain() async {
    let client = CloudClient(transport: StubTransport(status: 401, json: #"{"code":"sign_in_required"}"#), token: { "t" })
    await #expect(throws: CloudError.signInRequired) { try await client.library(space: nil) }
    let spaces = CloudClient(transport: StubTransport(status: 401, json: #"{"code":"sign_in_required"}"#), token: { "t" })
    await #expect(throws: CloudError.signInRequired) { try await spaces.spaces() }
  }
}
