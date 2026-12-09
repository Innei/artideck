import ArtideckKit
import Foundation
import Testing

struct ArtifactLinkTests {
  @Test(arguments: [
    ("https://artideck.dev/a/0123456789abcdefghijK", "0123456789abcdefghijK", nil),
    ("https://artideck.dev/a/0123456789abcdefghijK/", "0123456789abcdefghijK", nil),
    ("https://artideck.dev/a/0123456789abcdefghijK?key=s3cret", "0123456789abcdefghijK", "s3cret"),
    ("artideck://a/0123456789abcdefghijK?key=s3cret", "0123456789abcdefghijK", "s3cret"),
    ("https://artideck.dev/a/0123456789abcdef0123456789abcdef", "0123456789abcdef0123456789abcdef", nil),
  ])
  func readsArtifactLinks(text: String, id: String, key: String?) throws {
    let link = try #require(ArtifactLink(url: URL(string: text)!))
    #expect(link.id == id)
    #expect(link.key == key)
  }

  @Test(arguments: [
    "https://example.com/a/0123456789abcdefghijK",
    "https://artideck.dev/u/innei",
    "https://artideck.dev/a/short",
    "https://artideck.dev/a/0123456789abcdefghijK/view",
    "http://artideck.dev/a/0123456789abcdefghijK",
    "artideck://open/0123456789abcdefghijK",
  ])
  func ignoresEverythingElse(text: String) {
    #expect(ArtifactLink(url: URL(string: text)!) == nil)
  }

  @Test func aReferenceKeepsTheBoardItPointsAt() throws {
    let link = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK?board=archie-direct&key=k1&utm=x")!))
    #expect(link.key == "k1")
    #expect(link.target == ["board": "archie-direct"])
    #expect(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK")!)?.target == [:])
  }

  @Test func aLocalCloudOriginReadsItsOwnLinks() throws {
    let origin = URL(string: "http://localhost:8787")!
    let link = try #require(ArtifactLink(url: URL(string: "http://localhost:8787/a/0123456789abcdefghijK?key=k1")!, origin: origin))
    #expect(link.id == "0123456789abcdefghijK")
    #expect(link.key == "k1")
    #expect(ArtifactLink(text: "see http://localhost:8787/a/0123456789abcdefghijK", origin: origin)?.id == "0123456789abcdefghijK")
    #expect(ArtifactLink(url: URL(string: "http://localhost:9999/a/0123456789abcdefghijK")!, origin: origin) == nil)
  }

  @Test func pastedTextMayCarrySpacesAndWords() throws {
    let link = try #require(ArtifactLink(text: "  看这个 https://artideck.dev/a/0123456789abcdefghijK?key=k1 \n"))
    #expect(link.id == "0123456789abcdefghijK")
    #expect(link.key == "k1")
    #expect(ArtifactLink(text: "no link here") == nil)
  }

  @Test func theWebAddressKeepsTheShareKey() {
    let link = ArtifactLink(id: "0123456789abcdefghijK", key: "k 1")
    #expect(link.webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK?key=k%201")
  }
}
