@testable import ArtideckKit
import Foundation
import Testing

struct DocumentAssetTests {
  @Test func aContentBaseMovesOntoTheAppSchemeAndBack() throws {
    let base = URL(string: "https://content.artideck.dev/ab12/7/3.owner.tok/")!
    let local = try #require(DocumentAsset.hostBase(for: base))
    #expect(local.absoluteString == "artideck-doc://asset/content.artideck.dev/ab12/7/3.owner.tok/")
    let image = URL(string: "images/a%20b.png", relativeTo: local)!.absoluteURL
    #expect(
      DocumentAsset.remote(for: image, allowedHosts: ["content.artideck.dev"])?.absoluteString
        == "https://content.artideck.dev/ab12/7/3.owner.tok/images/a%20b.png"
    )
  }

  @Test func onlyTheContentHostIsFetched() {
    let elsewhere = URL(string: "artideck-doc://asset/evil.example/x.png")!
    #expect(DocumentAsset.remote(for: elsewhere, allowedHosts: ["content.artideck.dev"]) == nil)
    #expect(DocumentAsset.remote(for: URL(string: "artideck-doc://host/app-host.html")!, allowedHosts: ["host"]) == nil)
    #expect(DocumentAsset.hostBase(for: URL(string: "http://content.artideck.dev/x/")!) == nil)
  }

  @Test func pageFilesStayInsideTheBundleFolder() {
    #expect(DocumentAsset.bundlePath(for: URL(string: "artideck-doc://host/app-host.html")!) == "app-host.html")
    #expect(DocumentAsset.bundlePath(for: URL(string: "artideck-doc://host/chunks/a-1.js?v=2")!) == "chunks/a-1.js")
    #expect(DocumentAsset.bundlePath(for: URL(string: "artideck-doc://host/../secret")!) == nil)
    #expect(DocumentAsset.bundlePath(for: URL(string: "artideck-doc://host/")!) == nil)
    #expect(DocumentAsset.bundlePath(for: URL(string: "artideck-doc://asset/x.png")!) == nil)
    #expect(DocumentAsset.mimeType(for: "app-host.js") == "text/javascript")
    #expect(DocumentAsset.mimeType(for: "a.woff2") == "font/woff2")
  }
}
