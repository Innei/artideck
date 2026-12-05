import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import LexicalListPlugin
import Testing

@MainActor
struct SnapshotLoadingTests {
  private func fixture(_ name: String) throws -> JSONValue {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
  }

  private func load(_ state: JSONValue, contentBase: URL? = nil) throws -> Editor {
    let editor = DocumentEditor.headless()
    try DocumentEditor.load(state, contentBase: contentBase, into: editor)
    return editor
  }

  @Test func aPublishedDocumentLoadsEveryTopLevelBlockInOrder() throws {
    let state = try fixture("published-state")
    let editor = try load(state)
    try editor.read {
      let blocks = try #require(getRoot()).getChildren()
      #expect(blocks.count == 39)
      let heading = try #require(blocks[0] as? HeadingNode)
      #expect(heading.getTag() == .h1)
      #expect(heading.getTextContent().trimmingCharacters(in: .newlines) == "Artboard：Verify 页抽离、页面大纲、「全部通过」与小地图")
      #expect(blocks[1] is ParagraphNode)
      #expect((blocks[2] as? HeadingNode)?.getTag() == .h2)
      let list = try #require(blocks[6] as? ListNode)
      #expect(list.getListType() == .bullet)
      #expect(list.getChildren().allSatisfy { $0 is ListItemNode })
    }
  }

  @Test func blocksThisBuildCannotDrawBecomePlaceholdersThatKeepTheirSource() throws {
    let table: JSONValue = .object([
      "type": .string("poll"), "version": .number(1),
      "children": .array([.object(["type": .string("option"), "version": .number(1), "children": .array([])])]),
    ])
    let ref: JSONValue = .object(["type": .string("mention-future"), "version": .number(1), "to": .string("artboard/x")])
    let editor = try load(Self.document([
      table,
      Self.paragraph([.object(["type": .string("text"), "text": .string("see "), "format": .number(0), "version": .number(1)]), ref]),
    ]))
    try editor.read {
      let blocks = try #require(getRoot()).getChildren()
      let block = try #require(blocks[0] as? OpaqueNode)
      #expect(block.isBlock)
      #expect(block.original == table)
      let inline = try #require((blocks[1] as? ParagraphNode)?.getChildren().last as? OpaqueNode)
      #expect(inline.isBlock == false)
      #expect(inline.original == ref)
    }
  }

  @Test func relativeImageSourcesResolveAgainstTheContentBase() throws {
    let image: JSONValue = .object([
      "type": .string("image"), "version": .number(1), "src": .string("assets/shot.png"),
      "altText": .string("A shot"), "width": .number(1200), "height": .number(600),
    ])
    let editor = try load(Self.document([image]), contentBase: URL(string: "https://content.artideck.dev/c/abc/3/"))
    try editor.read {
      let node = try #require(getRoot()?.getChildren().first as? ImageNode)
      #expect(node.source == URL(string: "https://content.artideck.dev/c/abc/3/assets/shot.png"))
      #expect(node.src == "assets/shot.png")
      #expect(node.altText == "A shot")
      #expect(node.aspect == 0.5)
    }
  }

  static func document(_ children: [JSONValue]) -> JSONValue {
    .object(["root": .object([
      "type": .string("root"), "version": .number(1), "direction": .null, "format": .string(""), "indent": .number(0),
      "children": .array(children),
    ])])
  }

  static func paragraph(_ children: [JSONValue]) -> JSONValue {
    .object(["type": .string("paragraph"), "version": .number(1), "direction": .null, "format": .string(""), "indent": .number(0), "children": .array(children)])
  }
}
