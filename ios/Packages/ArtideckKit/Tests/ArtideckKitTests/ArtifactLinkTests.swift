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

  @Test(arguments: [
    ("https://artideck.dev/a/0123456789abcdefghijK/brief", "brief"),
    ("https://artideck.dev/a/0123456789abcdefghijK/dup-pi?key=k1", "dup-pi"),
    ("artideck://a/0123456789abcdefghijK/brief", "brief"),
    ("https://artideck.dev/a/0123456789abcdefghijK/index", nil),
    ("https://artideck.dev/a/0123456789abcdefghijK", nil),
  ])
  func aDocumentPageLinkNamesItsPage(text: String, page: String?) throws {
    let link = try #require(ArtifactLink(url: URL(string: text)!))
    #expect(link.id == "0123456789abcdefghijK")
    #expect(link.page == page)
  }

  @Test(arguments: [
    "https://artideck.dev/a/0123456789abcdefghijK/view",
    "https://artideck.dev/a/0123456789abcdefghijK/embed",
    "https://artideck.dev/a/0123456789abcdefghijK/Brief",
    "https://artideck.dev/a/0123456789abcdefghijK/-brief",
    "https://artideck.dev/a/0123456789abcdefghijK/brief/more",
  ])
  func addressesThatAreNotPagesAreNotLinks(text: String) {
    #expect(ArtifactLink(url: URL(string: text)!) == nil)
  }

  @Test func aPageKeepsItsAddressTheShareKeyAndItsOwnCacheEntry() {
    let home = ArtifactLink(id: "0123456789abcdefghijK", key: "k1")
    let brief = home.onPage("brief")
    #expect(brief.webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK/brief?key=k1")
    #expect(brief.onPage("index").webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK?key=k1")
    #expect(brief.onPage(nil).page == nil)
    #expect(home.cacheKey == "0123456789abcdefghijK")
    #expect(brief.cacheKey != home.cacheKey)
    #expect(brief.cacheKey != home.onPage("batch").cacheKey)
  }

  @Test func theWebAddressKeepsWhatTheLinkPointsAt() throws {
    let link = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK?key=k1&frame=f1&board=b1&slide=3")!))
    #expect(link.webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK?key=k1&board=b1&frame=f1&slide=3")
    let page = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK/brief?block=x9")!))
    #expect(page.webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK/brief?block=x9")
  }

  @Test func theViewPageNamesThePageAndWhatTheLinkPointsAt() throws {
    let page = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK/brief?key=k1&block=x9")!))
    #expect(page.viewURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK/view?key=k1&page=brief&block=x9")
    let board = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK?page=r2&group=g1")!))
    #expect(board.viewURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK/view?group=g1&page=r2")
  }

  @Test func theAppAddressKeepsThePageAndWhatTheLinkPointsAt() throws {
    let link = try #require(ArtifactLink(url: URL(string: "https://artideck.dev/a/0123456789abcdefghijK/brief?key=k%201&block=x9")!))
    #expect(link.appURL.absoluteString == "artideck://a/0123456789abcdefghijK/brief?key=k%201&block=x9")
    #expect(ArtifactLink(url: link.appURL) == link)
  }

  @Test func theWebAddressKeepsTheShareKey() {
    let link = ArtifactLink(id: "0123456789abcdefghijK", key: "k 1")
    #expect(link.webURL.absoluteString == "https://artideck.dev/a/0123456789abcdefghijK?key=k%201")
  }
}
