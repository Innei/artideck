import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Testing
import UIKit

@MainActor
struct DocumentAnchorTests {
  private func view() throws -> DocumentView {
    let url = try #require(Bundle.module.url(forResource: "published-state", withExtension: "json", subdirectory: "Fixtures"))
    let view = DocumentView(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
    try view.load(try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url)), contentBase: nil)
    view.layoutIfNeeded()
    return view
  }

  private func range(of quote: String, in view: DocumentView) -> NSRange {
    (view.lexicalView.textView.textStorage.string as NSString).range(of: quote)
  }

  @Test func blocksAreListedByTheirIdsInDocumentOrder() throws {
    let ids = try view().blockIds()
    #expect(ids.count == 39)
    #expect(Array(ids.prefix(3)) == ["6Y7FnuiV", "BiULbsHE", "OQkp1V3Q"])
  }

  @Test func aSelectionAnchorsToTheBlockItStartsInWithTheSelectedText() throws {
    let view = try view()
    let quote = "变成常驻的验证入口"
    #expect(view.anchor(for: range(of: quote, in: view)) == DocumentAnchor(blockId: "BiULbsHE", quote: quote))
    #expect(view.anchor(for: range(of: "为什么", in: view)) == DocumentAnchor(blockId: "OQkp1V3Q", quote: "为什么"))
  }

  @Test func aSelectionAcrossBlocksQuotesOnlyTheFirstBlock() throws {
    let view = try view()
    let start = range(of: "与小地图", in: view)
    let end = range(of: "把画板里", in: view)
    let across = NSRange(location: start.location, length: NSMaxRange(end) - start.location)
    #expect(view.anchor(for: across) == DocumentAnchor(blockId: "6Y7FnuiV", quote: "与小地图"))
  }

  @Test func scrollingToAnUnknownBlockDoesNothing() throws {
    let view = try view()
    #expect(!view.scroll(toBlock: "missing"))
    #expect(view.scroll(toBlock: "OQkp1V3Q"))
  }
}
