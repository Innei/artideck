import ArtideckKit
import Foundation
import Testing

private let spacesJSON = #"{"spaces":[{"id":"u1","kind":"personal","slug":null,"name":null,"role":"owner","plan":"free"},{"id":"team-acme","kind":"team","slug":"acme","name":"Acme","role":"member","plan":"team"}]}"#
private let personalJSON = #"{"artifacts":[{"id":"0uy4BS7RShR94jJjyFc2g","url":"https://artideck.dev/a/0uy4BS7RShR94jJjyFc2g","type":"document","title":"Mine","project":"innei/ryugi-cloud","updatedAt":"2026-12-06T08:00:00.000Z","version":1}]}"#
private let teamJSON = #"{"artifacts":[{"id":"rrrTXBgtSIz3NwKG5aAPT","url":"https://artideck.dev/a/rrrTXBgtSIz3NwKG5aAPT","type":"artboard","title":"Team board","project":"acme/web","updatedAt":"2026-12-06T07:00:00.000Z","version":2,"waiting":1}]}"#

private final class MemoryStub: SpaceMemory, @unchecked Sendable {
  var saved: [String: String] = [:]
  func space(for login: String) -> String? { saved[login] }
  func remember(_ space: String?, for login: String) { saved[login] = space }
}

private func ok(_ json: String) -> (Int, Data) { (200, Data(json.utf8)) }

@MainActor
struct LibraryStoreTests {
  @Test func theFirstLoadReadsThePersonalLibrary() async throws {
    let transport = StubTransport([ok(spacesJSON), ok(personalJSON)])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: MemoryStub())
    #expect(store.state == .loading)
    await store.load()

    #expect(store.state == .loaded)
    #expect(store.space?.id == "u1")
    #expect(store.spaces.map(\.id) == ["u1", "team-acme"])
    #expect(store.layout?.recent.map(\.title) == ["Mine"])
    #expect(transport.requests.map { $0.url!.absoluteString } == [
      "https://artideck.dev/api/account/spaces",
      "https://artideck.dev/api/account/artifacts",
    ])
  }

  @Test func thePersonalSpaceComesFirstAndTeamsFollowByName() async throws {
    let json = #"{"spaces":[{"id":"t-zeta","kind":"team","slug":"zeta","name":"Zeta","role":"member","plan":"team"},{"id":"t-acme","kind":"team","slug":"acme","name":"acme","role":"member","plan":"team"},{"id":"u1","kind":"personal","slug":null,"name":null,"role":"owner","plan":"free"},{"id":"t-beta","kind":"team","slug":"beta","name":"Beta","role":"owner","plan":"team"}]}"#
    let store = LibraryStore(client: CloudClient(transport: StubTransport([ok(json), ok(personalJSON)]), token: { "t" }), login: "innei", memory: MemoryStub())
    await store.load()
    #expect(store.spaces.map(\.id) == ["u1", "t-acme", "t-beta", "t-zeta"])
  }

  @Test func searchUsesTheShownNameOfUntitledItems() async throws {
    let untitled = #"{"artifacts":[{"id":"0uy4BS7RShR94jJjyFc2g","url":"https://artideck.dev/a/0uy4BS7RShR94jJjyFc2g","type":"document","title":null,"project":null,"updatedAt":"2026-12-06T08:00:00.000Z","version":1}]}"#
    let store = LibraryStore(client: CloudClient(transport: StubTransport([ok(spacesJSON), ok(untitled)]), token: { "t" }), login: "innei", memory: MemoryStub())
    store.typeName = { _ in "文档" }
    await store.load()
    store.query = "文档 0uy4"
    #expect(store.layout?.recent.count == 1)
  }

  @Test func theRememberedTeamOpensAgain() async throws {
    let memory = MemoryStub()
    memory.saved["innei"] = "team-acme"
    let transport = StubTransport([ok(spacesJSON), ok(teamJSON)])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: memory)
    await store.load()

    #expect(store.space?.id == "team-acme")
    #expect(store.layout?.recent.map(\.title) == ["Team board"])
    #expect(transport.requests.last?.url?.absoluteString == "https://artideck.dev/api/account/artifacts?space=team-acme")
  }

  @Test func aTeamThatIsGoneFallsBackToThePersonalSpaceAndIsForgotten() async throws {
    let memory = MemoryStub()
    memory.saved["innei"] = "team-gone"
    let transport = StubTransport([ok(spacesJSON), ok(personalJSON)])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: memory)
    await store.load()

    #expect(store.space?.id == "u1")
    #expect(memory.saved["innei"] == nil)
    #expect(transport.requests.last?.url?.absoluteString == "https://artideck.dev/api/account/artifacts")
  }

  @Test func anotherAccountDoesNotInheritTheRememberedTeam() async throws {
    let memory = MemoryStub()
    memory.saved["someone-else"] = "team-acme"
    let transport = StubTransport([ok(spacesJSON), ok(personalJSON)])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: memory)
    await store.load()
    #expect(store.space?.id == "u1")
  }

  @Test func switchingSpaceClearsTheProjectFilterRemembersItAndReloads() async throws {
    let memory = MemoryStub()
    let transport = StubTransport([ok(spacesJSON), ok(personalJSON), ok(teamJSON)])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: memory)
    await store.load()
    store.project = .named("innei/ryugi-cloud")
    await store.select(space: "team-acme")

    #expect(store.project == nil)
    #expect(store.space?.id == "team-acme")
    #expect(memory.saved["innei"] == "team-acme")
    #expect(store.layout?.recent.map(\.title) == ["Team board"])
    await store.select(space: "u1")
    #expect(memory.saved["innei"] == nil)
  }

  @Test func aFailedFirstLoadShowsTheReason() async throws {
    let transport = StubTransport([(503, Data(#"{"code":"down"}"#.utf8))])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: MemoryStub())
    await store.load()
    #expect(store.state == .failed(.server(status: 503, code: "down")))
    #expect(store.layout == nil)
  }

  @Test func aFailedRefreshKeepsWhatIsShown() async throws {
    let transport = StubTransport([ok(spacesJSON), ok(personalJSON), (503, Data())])
    let store = LibraryStore(client: CloudClient(transport: transport, token: { "t" }), login: "innei", memory: MemoryStub())
    await store.load()
    await store.load()
    #expect(store.state == .loaded)
    #expect(store.layout?.recent.map(\.title) == ["Mine"])
  }

  @Test(arguments: [0, 1])
  func aRevokedTokenSignsOut(failingCall: Int) async throws {
    let unauthorized = (401, Data(#"{"code":"sign_in_required"}"#.utf8))
    let responses = failingCall == 0 ? [unauthorized] : [ok(spacesJSON), unauthorized]
    let store = LibraryStore(client: CloudClient(transport: StubTransport(responses), token: { "t" }), login: "innei", memory: MemoryStub())
    var signedOut = 0
    store.onSignedOut = { signedOut += 1 }
    await store.load()
    #expect(signedOut == 1)
  }

  @Test func changesAreAnnounced() async throws {
    let store = LibraryStore(client: CloudClient(transport: StubTransport([ok(spacesJSON), ok(personalJSON)]), token: { "t" }), login: "innei", memory: MemoryStub())
    var changes = 0
    store.onChange = { changes += 1 }
    await store.load()
    let afterLoad = changes
    store.query = "mine"
    #expect(afterLoad > 0)
    #expect(changes == afterLoad + 1)
    #expect(store.layout?.searching == true)
  }
}
