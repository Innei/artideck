import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import LexicalListPlugin
import Testing
import UIKit

@MainActor
struct ListItemBlockTests {
  private func text(_ value: String) -> JSONValue {
    .object(["type": "text", "text": .string(value), "version": 1, "format": 0, "detail": 0, "mode": "normal", "style": ""])
  }

  private func paragraph(_ id: String, _ value: String) -> JSONValue {
    .object(["type": "paragraph", "version": 1, "$": .object(["blockId": .string(id)]), "children": .array([text(value)])])
  }

  private func list(_ id: String?, _ items: [JSONValue]) -> JSONValue {
    var fields: [String: JSONValue] = ["type": "list", "version": 1, "listType": "bullet", "start": 1, "tag": "ul", "children": .array(items)]
    if let id { fields["$"] = .object(["blockId": .string(id)]) }
    return .object(fields)
  }

  private func item(_ id: String, _ value: String, _ nested: JSONValue? = nil) -> JSONValue {
    .object(["type": "listitem", "version": 1, "value": 1, "$": .object(["blockId": .string(id)]), "children": .array([text(value)] + (nested.map { [$0] } ?? []))])
  }

  private func state(_ children: [JSONValue]) -> JSONValue {
    .object(["root": .object(["type": "root", "version": 1, "children": .array(children)])])
  }

  private var nestedDocument: JSONValue {
    state([paragraph("p1", "Intro"), list("l1", [item("i1", "First", list(nil, [item("i2", "Nested")])), item("i3", "Third")])])
  }

  private func view() throws -> DocumentView {
    let view = DocumentView(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
    try view.load(nestedDocument, contentBase: nil)
    view.layoutIfNeeded()
    return view
  }

  private func range(of quote: String, in view: DocumentView) -> NSRange {
    (view.lexicalView.textView.textStorage.string as NSString).range(of: quote)
  }

  @Test func listItemsAtAnyDepthAreBlocksAfterTheirList() throws {
    #expect(try view().blockIds() == ["p1", "l1", "i1", "i2", "i3"])
  }

  @Test func aSelectionInANestedItemAnchorsToThatItem() throws {
    let view = try view()
    #expect(view.anchor(for: range(of: "est", in: view)) == DocumentAnchor(blockId: "i2", quote: "est"))
  }

  @Test func aSelectionStartingInAParentItemQuotesOnlyItsOwnText() throws {
    let view = try view()
    let start = range(of: "First", in: view)
    let end = range(of: "Nested", in: view)
    let across = NSRange(location: start.location, length: NSMaxRange(end) - start.location)
    #expect(view.anchor(for: across) == DocumentAnchor(blockId: "i1", quote: "First"))
  }

  @Test func anItemIsNamedByItsOwnTextWithoutItsNestedList() throws {
    let view = try view()
    #expect(view.blockText("i1") == "First")
    #expect(view.blockText("i2") == "Nested")
    #expect(view.scroll(toBlock: "i2"))
  }

  private func headless(_ document: JSONValue) throws -> Editor {
    let editor = DocumentEditor.headless()
    try DocumentEditor.load(document, contentBase: nil, into: editor)
    return editor
  }

  private var flatList: JSONValue {
    state([list("l1", [item("a", "one"), item("b", "two")])])
  }

  private func items(_ editor: Editor) throws -> [(id: String?, text: String, indent: Int)] {
    var out: [(id: String?, text: String, indent: Int)] = []
    func walk(_ node: Node) {
      if let item = node as? ListItemNode {
        let own = item.getChildren().filter { !($0 is ListNode) }.map { $0.getTextContent() }.joined()
        out.append((item.getStateString("blockId"), own, item.getIndent()))
      }
      for child in (node as? ElementNode)?.getChildren() ?? [] { walk(child) }
    }
    try editor.read { if let root = getRoot() { walk(root) } }
    return out
  }

  private func itemNode(_ id: String) throws -> ListItemNode {
    var found: [ListItemNode] = []
    func walk(_ node: Node) {
      if let item = node as? ListItemNode, item.getStateString("blockId") == id { found.append(item) }
      for child in (node as? ElementNode)?.getChildren() ?? [] { walk(child) }
    }
    if let root = getRoot() { walk(root) }
    return try #require(found.first)
  }

  private func caret(in id: String, at offset: Int) throws {
    let text = try #require(try itemNode(id).getFirstChild() as? TextNode)
    try setSelection(RangeSelection(
      anchor: Point(key: text.getKey(), offset: offset, type: .text),
      focus: Point(key: text.getKey(), offset: offset, type: .text),
      format: TextFormat()
    ))
  }

  @Test func enterInAnItemLeavesItsIdOnTheItemItSplitFrom() throws {
    let editor = try headless(flatList)
    try editor.update {
      try caret(in: "a", at: 3)
      try #require(try getSelection() as? RangeSelection).insertParagraph()
    }
    let after = try items(editor)
    #expect(after.map(\.text) == ["one", "", "two"])
    #expect(after.map(\.id) == ["a", nil, "b"])
  }

  @Test func indentingAndOutdentingAnItemKeepsItsId() throws {
    let editor = try headless(flatList)
    try editor.update { try itemNode("b").setIndent(1) }
    #expect(try items(editor).filter { $0.id != nil }.map { "\($0.id!):\($0.indent)" } == ["a:0", "b:1"])
    try editor.update { try itemNode("b").setIndent(0) }
    #expect(try items(editor).filter { $0.id != nil }.map { "\($0.id!):\($0.indent)" } == ["a:0", "b:0"])
  }

  @Test func switchingTheListTypeKeepsEveryItemId() throws {
    let editor = try headless(flatList)
    try editor.update {
      let first = try #require(try itemNode("a").getFirstChild() as? TextNode)
      let last = try #require(try itemNode("b").getFirstChild() as? TextNode)
      try setSelection(RangeSelection(
        anchor: Point(key: first.getKey(), offset: 0, type: .text),
        focus: Point(key: last.getKey(), offset: 3, type: .text),
        format: TextFormat()
      ))
    }
    try BlockFormat.list(ordered: true).apply(to: editor)
    #expect(BlockFormat.current(in: editor) == .list(ordered: true))
    #expect(try items(editor).map(\.id) == ["a", "b"])
  }

  @Test func backspaceAtTheStartOfAnItemLeavesNoIdOnTwoBlocks() throws {
    let editor = try headless(flatList)
    try editor.update {
      try caret(in: "b", at: 0)
      try #require(try getSelection() as? RangeSelection).deleteCharacter(isBackwards: true)
    }
    var ids: [String] = []
    try editor.read {
      func walk(_ node: Node) {
        if let id = node.getStateString("blockId") { ids.append(id) }
        for child in (node as? ElementNode)?.getChildren() ?? [] { walk(child) }
      }
      if let root = getRoot() { walk(root) }
    }
    #expect(Set(ids).count == ids.count)
    #expect(ids.contains("a"))
  }
}
