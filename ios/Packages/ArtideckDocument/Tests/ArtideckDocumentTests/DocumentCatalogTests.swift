@testable import ArtideckDocument
import ArtideckKit
import Foundation
import Testing

@MainActor
struct DocumentCatalogTests {
  private let lexicalTypes: Set<String> = [
    "heading", "paragraph", "quote", "list", "listitem", "code-block", "image", "link", "horizontalrule", "linebreak", "text",
  ]

  @Test func theCatalogShowsEveryNodeTheRendererKnows() throws {
    var seen = Set<String>()
    func walk(_ node: JSONValue) {
      if let type = node["type"]?.string { seen.insert(type) }
      node["children"]?.array?.forEach(walk)
    }
    walk(try #require(try DocumentCatalog.state()["root"]))
    #expect(KeptNodes.types.union(lexicalTypes).subtracting(seen).sorted() == [])
  }

  @Test func theCatalogLoadsWithItsBundledAssets() throws {
    let base = try #require(DocumentCatalog.contentBase)
    #expect(FileManager.default.fileExists(atPath: base.appending(path: "assets/canvas.png").path))
    try DocumentView().load(DocumentCatalog.state(), contentBase: base)
  }
}
