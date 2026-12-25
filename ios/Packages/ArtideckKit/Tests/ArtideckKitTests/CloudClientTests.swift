@testable import ArtideckKit
import Foundation
import Testing

struct CloudClientTests {
  private let link = ArtifactLink(id: "0123456789abcdefghijK", key: "k1")

  @Test func readsAPublishedDocumentWithTheAppTokenAndShareKey() async throws {
    let transport = StubTransport([(200, try fixture("artifact-document.json"))])
    let client = CloudClient(transport: transport, token: { "tok_123" })
    let artifact = try await client.artifact(link)

    let request = try #require(transport.requests.first)
    #expect(request.url?.absoluteString == "https://artideck.dev/api/a/0123456789abcdefghijK?key=k1")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok_123")
    #expect(artifact.type == .document)
    #expect(artifact.title == "Retry policy")
    #expect(artifact.version == 3)
    #expect(artifact.published)
    #expect(artifact.owner == false)
    #expect(artifact.contentBase?.absoluteString == "https://content.artideck.dev/c/abc/3/")
    #expect(artifact.payload?["state"]?["root"]?["type"]?.string == "root")
  }

  @Test func aDocumentPageIsReadByName() async throws {
    let transport = StubTransport([(200, try fixture("artifact-document.json")), (200, try fixture("artifact-document.json"))])
    let client = CloudClient(transport: transport, token: { "tok_123" })
    _ = try await client.artifact(link.onPage("brief"))
    _ = try await client.artifact(link.onPage("index"))
    #expect(transport.requests.map { $0.url?.absoluteString } == [
      "https://artideck.dev/api/a/0123456789abcdefghijK?key=k1&page=brief",
      "https://artideck.dev/api/a/0123456789abcdefghijK?key=k1",
    ])
  }

  @Test func signedOutReadsSendNoAuthorization() async throws {
    let transport = StubTransport([(200, try fixture("artifact-document.json"))])
    let client = CloudClient(transport: transport, token: { nil })
    _ = try await client.artifact(ArtifactLink(id: "0123456789abcdefghijK"))
    #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)
    #expect(transport.requests.first?.url?.query == nil)
  }

  @Test func anUnpublishedArtifactHasNoPayload() async throws {
    let json = #"{"type":"artboard","title":null,"updatedAt":"2026-12-01T00:00:00Z","visibility":"private","owner":true,"access":"owner","published":false,"contentBase":null,"liveContentBase":"https://content.artideck.dev/live/x/","payload":null}"#
    let client = CloudClient(transport: StubTransport(status: 200, json: json), token: { "t" })
    let artifact = try await client.artifact(link)
    #expect(artifact.type == .artboard)
    #expect(artifact.published == false)
    #expect(artifact.payload == nil)
    #expect(artifact.liveContentBase != nil)
  }

  @Test func blocksLoadTheirAssetsFromTheLiveCopyWhenNothingIsPublished() async throws {
    let json = #"{"type":"document","title":null,"updatedAt":"2026-12-01T00:00:00Z","visibility":"private","owner":true,"access":"owner","published":false,"contentBase":null,"liveContentBase":"https://content.artideck.dev/live/x/","payload":null}"#
    let artifact = try await CloudClient(transport: StubTransport(status: 200, json: json), token: { "t" }).artifact(link)
    #expect(artifact.blockContentBase?.absoluteString == "https://content.artideck.dev/live/x/")
  }

  @Test func blocksPreferThePublishedAssets() async throws {
    let json = #"{"type":"document","title":null,"updatedAt":"2026-12-01T00:00:00Z","visibility":"private","owner":true,"access":"owner","published":true,"contentBase":"https://content.artideck.dev/p/x/","liveContentBase":"https://content.artideck.dev/live/x/","payload":null}"#
    let artifact = try await CloudClient(transport: StubTransport(status: 200, json: json), token: { "t" }).artifact(link)
    #expect(artifact.blockContentBase?.absoluteString == "https://content.artideck.dev/p/x/")
  }

  @Test func aTypeThisBuildDoesNotKnowIsKeptByName() async throws {
    let json = #"{"type":"hologram","title":"x","updatedAt":"2026-12-01T00:00:00Z","visibility":"public","owner":false,"access":"public","published":true,"contentBase":null,"payload":{}}"#
    let client = CloudClient(transport: StubTransport(status: 200, json: json), token: { nil })
    #expect(try await client.artifact(link).type == .other("hologram"))
  }

  @Test(arguments: [
    (401, CloudError.signInRequired),
    (403, CloudError.forbidden),
    (404, CloudError.notFound),
    (410, CloudError.linkExpired),
  ])
  func errorStatusesMapToReasons(status: Int, expected: CloudError) async {
    let client = CloudClient(transport: StubTransport(status: status, json: #"{"error":"x","code":"y"}"#), token: { nil })
    await #expect(throws: expected) { try await client.artifact(link) }
  }

  @Test func otherFailuresCarryTheServerCode() async {
    let client = CloudClient(transport: StubTransport(status: 429, json: #"{"error":"slow down","code":"rate_limited"}"#), token: { nil })
    await #expect(throws: CloudError.server(status: 429, code: "rate_limited")) { try await client.artifact(link) }
  }
}
