import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import LexicalListPlugin
import Loro
import LoroBinding
import Testing
import UIKit

@MainActor
struct EditingTests {
  @Test(arguments: [
    (RevisionAuthor(name: "Ada \"L\"/x 李", avatar: "https://cdn.example/a b.png"), "human\n{\"author\":\"Ada \\\"L\\\"/x 李\",\"avatar\":\"https://cdn.example/a b.png\"}"),
    (RevisionAuthor(name: "Ada", model: "opus", avatar: "https://x/y"), "human\n{\"author\":\"Ada\",\"model\":\"opus\",\"avatar\":\"https://x/y\"}"),
    (RevisionAuthor(name: ""), "human"),
    (RevisionAuthor(name: "tab\tline\nend"), "human\n{\"author\":\"tab\\tline\\nend\"}"),
  ])
  func aRevisionMessageNamesItsAuthorTheWayTheWebDoes(author: RevisionAuthor, expected: String) {
    #expect(Revision.message(Revision.human, author: author) == expected)
  }

  @Test func aRevisionWithoutAnAuthorIsJustItsSource() {
    #expect(Revision.message(Revision.human, author: nil) == "human")
  }

  private func fixture(_ name: String) throws -> JSONValue {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
  }

  private func paragraph(_ text: String) -> JSONValue {
    .object(["type": "paragraph", "version": 1, "children": .array([.object(["type": "text", "text": .string(text), "version": 1, "format": 0, "detail": 0, "mode": "normal", "style": ""])])])
  }

  private func editableView() throws -> DocumentView {
    let blocks = try #require(fixture("every-block")["root"]?["children"]?.array)
    let table = try #require(blocks.first { $0["type"]?.string == "table" })
    let state: JSONValue = .object(["root": .object(["type": "root", "version": 1, "children": .array([paragraph("before"), table, paragraph("after"), paragraph("end")])])])
    let view = DocumentView(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
    try view.load(state, contentBase: URL(string: "https://content.artideck.dev/c/x/1/"))
    view.setEditable(true)
    return view
  }

  private func blockTypes(_ editor: Editor) throws -> [String] {
    var types: [String] = []
    try editor.read { types = getRoot()?.getChildren().map(\.type.rawValue) ?? [] }
    return types
  }

  private func selectAcrossTable(_ editor: Editor) throws {
    try editor.update {
      let root = try #require(getRoot())
      let texts = textNodes(root)
      let anchor = Point(key: texts[0].getKey(), offset: 2, type: .text)
      let focus = Point(key: texts[1].getKey(), offset: 2, type: .text)
      try setSelection(RangeSelection(anchor: anchor, focus: focus, format: TextFormat()))
    }
  }

  @Test func typingOverALockedBlockChangesNothing() throws {
    let view = try editableView()
    let before = try DocumentEditor.export(view.editor)
    try selectAcrossTable(view.editor)
    _ = view.editor.dispatchCommand(type: .insertText, payload: "x")
    _ = view.editor.dispatchCommand(type: .insertParagraph)
    #expect(try DocumentEditor.export(view.editor) == before)
  }

  @Test func deletingALockedBlockRemovesItWhole() throws {
    let view = try editableView()
    let before = try blockTypes(view.editor)
    try selectAcrossTable(view.editor)
    _ = view.editor.dispatchCommand(type: .deleteCharacter, payload: true)
    #expect(before == ["paragraph", "table", "paragraph", "paragraph"])
    #expect(try blockTypes(view.editor) == ["paragraph", "paragraph"])
    #expect(try view.editor.getEditorState().read { getRoot()?.getChildren().map { textNodes($0).map { $0.getTextPart() }.joined() } } == ["beter", "end"])
  }

  @Test(arguments: ["copy", "cut"])
  func aRangeAcrossALockedBlockPastedElsewhereReachesAPeerAsShown(take: String) throws {
    let view = try editableView()
    let base = URL(string: "https://content.artideck.dev/c/x/1/")
    let doc = LoroDoc()
    let binding = try LoroBinding(editor: view.editor, doc: doc, codec: DocumentEditor.loroCodec(contentBase: base))
    defer { binding.dispose() }
    let board = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: board.name) }
    try selectAcrossTable(view.editor)
    _ = view.editor.dispatchCommand(type: CommandType(rawValue: take), payload: board)
    try view.editor.update {
      let root = try #require(getRoot())
      let last = try #require(textNodes(root).last)
      _ = try last.select(anchorOffset: last.getTextPart().count, focusOffset: last.getTextPart().count)
    }
    _ = view.editor.dispatchCommand(type: .paste, payload: board)

    let peer = DocumentEditor.headless()
    let peerDoc = LoroDoc()
    _ = try peerDoc.import(bytes: doc.export(mode: .snapshot))
    let reader = try LoroBinding(editor: peer, doc: peerDoc, codec: DocumentEditor.loroCodec(contentBase: base))
    defer { reader.dispose() }
    let peerRoot = try #require(DocumentEditor.export(peer)["root"])
    let shownRoot = try #require(DocumentEditor.export(view.editor)["root"])
    #expect(LoroBindingTests.comparable(peerRoot) == LoroBindingTests.comparable(shownRoot))
    #expect(try blockTypes(view.editor) == ["paragraph", "table", "paragraph", "paragraph", "paragraph"] || take == "cut")
  }

  @Test func pastingOverALockedBlockChangesNothing() throws {
    let view = try editableView()
    let before = try DocumentEditor.export(view.editor)
    let board = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: board.name) }
    board.string = "pasted"
    try selectAcrossTable(view.editor)
    _ = view.editor.dispatchCommand(type: .paste, payload: board)
    #expect(try DocumentEditor.export(view.editor) == before)
  }

  @Test func aRangeEndingAfterALockedBlockDeletesOnlyThroughIt() throws {
    let view = try editableView()
    try view.editor.update {
      let root = try #require(getRoot())
      let first = try #require(textNodes(root).first)
      try setSelection(RangeSelection(
        anchor: Point(key: first.getKey(), offset: 2, type: .text),
        focus: Point(key: root.getKey(), offset: 2, type: .element),
        format: TextFormat()
      ))
    }
    _ = view.editor.dispatchCommand(type: .deleteCharacter, payload: true)
    #expect(try blockTypes(view.editor) == ["paragraph", "paragraph"], "\((try? blockTypes(view.editor)) ?? [])")
  }

  @Test func aRangeEndingBeforeAnotherLockedBlockKeepsThatBlockAndWhatFollows() throws {
    let blocks = try #require(fixture("every-block")["root"]?["children"]?.array)
    let table = try #require(blocks.first { $0["type"]?.string == "table" })
    let alert = try #require(blocks.first { $0["type"]?.string == "alert-quote" })
    let state: JSONValue = .object(["root": .object(["type": "root", "version": 1, "children": .array([paragraph("before"), table, alert, paragraph("end")])])])
    let view = DocumentView(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
    try view.load(state, contentBase: nil)
    view.setEditable(true)
    try view.editor.update {
      let root = try #require(getRoot())
      let first = try #require(textNodes(root).first)
      try setSelection(RangeSelection(
        anchor: Point(key: first.getKey(), offset: 2, type: .text),
        focus: Point(key: root.getKey(), offset: 2, type: .element),
        format: TextFormat()
      ))
    }
    _ = view.editor.dispatchCommand(type: .deleteCharacter, payload: true)
    #expect(try blockTypes(view.editor) == ["paragraph", "alert-quote", "paragraph"], "\((try? blockTypes(view.editor)) ?? [])")
  }

  @Test func turningEditingOffRemovesTheLock() throws {
    let view = try editableView()
    view.setEditable(false)
    try selectAcrossTable(view.editor)
    _ = view.editor.dispatchCommand(type: .deleteCharacter, payload: true)
    #expect(try blockTypes(view.editor).contains("table") == false)
  }

  private func headless(_ texts: [String]) throws -> Editor {
    let children: [JSONValue] = texts.map { text in
      .object(["type": "paragraph", "version": 1, "children": .array([.object(["type": "text", "text": .string(text), "version": 1, "format": 0, "detail": 0, "mode": "normal", "style": ""])])])
    }
    let editor = DocumentEditor.headless()
    try DocumentEditor.load(.object(["root": .object(["type": "root", "version": 1, "children": .array(children)])]), contentBase: nil, into: editor)
    return editor
  }

  private func selectAll(_ editor: Editor) throws {
    try editor.update {
      let root = try #require(getRoot())
      let texts = textNodes(root)
      let first = try #require(texts.first)
      let last = try #require(texts.last)
      try setSelection(RangeSelection(
        anchor: Point(key: first.getKey(), offset: 0, type: .text),
        focus: Point(key: last.getKey(), offset: last.getTextPart().count, type: .text),
        format: TextFormat()
      ))
    }
  }

  private func textNodes(_ node: Node) -> [TextNode] {
    if let text = node as? TextNode { return [text] }
    return (node as? ElementNode)?.getChildren().flatMap(textNodes) ?? []
  }

  private func shape(_ editor: Editor) throws -> [String] {
    var out: [String] = []
    try editor.read {
      for block in getRoot()?.getChildren() ?? [] {
        let text = { (node: Node) in textNodes(node).map { $0.getTextPart() }.joined() }
        if let heading = block as? HeadingNode { out.append("\(heading.getTag().rawValue):\(text(heading))") }
        else if let list = block as? ListNode { out.append("\(list.getListType().rawValue):" + list.getChildren().map(text).joined(separator: "|")) }
        else { out.append("\(block.type.rawValue):\(text(block))") }
      }
    }
    return out
  }

  @Test func applyingTheHeadingABlockAlreadyHasTurnsItBackIntoAParagraph() throws {
    let editor = try headless(["Hello"])
    try selectAll(editor)
    try BlockFormat.heading(2).apply(to: editor)
    #expect(try shape(editor) == ["h2:Hello"], "\((try? shape(editor)) ?? [])")
    #expect(BlockFormat.current(in: editor) == .heading(2))
    try BlockFormat.heading(2).apply(to: editor)
    #expect(try shape(editor) == ["paragraph:Hello"], "\((try? shape(editor)) ?? [])")
  }

  @Test func aListTogglesOnAndOffKeepingEveryLine() throws {
    let editor = try headless(["one", "two"])
    try selectAll(editor)
    try BlockFormat.list(ordered: false).apply(to: editor)
    #expect(try shape(editor) == ["bullet:one|two"], "\((try? shape(editor)) ?? [])")
    try selectAll(editor)
    try BlockFormat.list(ordered: false).apply(to: editor)
    #expect(try shape(editor) == ["paragraph:one", "paragraph:two"], "\((try? shape(editor)) ?? [])")
  }

  @Test func aQuoteAppliedToAListLineUnwrapsTheList() throws {
    let editor = try headless(["one", "two"])
    try selectAll(editor)
    try BlockFormat.list(ordered: true).apply(to: editor)
    try selectAll(editor)
    try BlockFormat.quote.apply(to: editor)
    #expect(try shape(editor) == ["quote:one", "quote:two"], "\((try? shape(editor)) ?? [])")
  }
}
