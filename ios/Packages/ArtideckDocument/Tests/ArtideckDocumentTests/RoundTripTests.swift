import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import Testing

@MainActor
struct RoundTripTests {
  private func fixture(_ name: String) throws -> JSONValue {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
    return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
  }

  private func roundTrip(_ state: JSONValue) throws -> (Editor, JSONValue) {
    let editor = DocumentEditor.headless()
    try DocumentEditor.load(state, contentBase: URL(string: "https://content.artideck.dev/c/x/1/"), into: editor)
    return (editor, try DocumentEditor.export(editor))
  }

  nonisolated private static let keptBlocks = [
    "table", "alert-quote", "details", "steps", "katex-block", "mermaid", "chart", "dynamic", "ref", "pending", "footnote-section",
  ]
  nonisolated private static let keptInlines = ["katex-inline", "footnote", "ref", "ask"]

  @Test(arguments: keptBlocks)
  func aKeptBlockExportsExactlyTheJSONItWasLoadedFrom(type: String) throws {
    let state = try fixture("every-block")
    let (editor, exported) = try roundTrip(state)
    let input = try #require(state["root"]?["children"]?.array)
    let output = try #require(exported["root"]?["children"]?.array)
    let index = try #require(input.firstIndex { $0["type"]?.string == type })
    #expect(output.count == input.count)
    #expect(output[index] == input[index])
    try editor.read {
      let node = try #require(getRoot()?.getChildren()[index] as? KeptNode)
      #expect(node.type.rawValue == type)
      #expect(node.isBlock)
    }
  }

  @Test(arguments: keptInlines)
  func aKeptInlineExportsExactlyTheJSONItWasLoadedFrom(type: String) throws {
    let state = try fixture("every-block")
    let (editor, exported) = try roundTrip(state)
    let input = try #require(state["root"]?["children"]?[1]?["children"]?.array)
    let output = try #require(exported["root"]?["children"]?[1]?["children"]?.array)
    let index = try #require(input.firstIndex { $0["type"]?.string == type })
    #expect(output[index] == input[index])
    try editor.read {
      let paragraph = try #require(getRoot()?.getChildren()[1] as? ParagraphNode)
      let node = try #require(paragraph.getChildren()[index] as? KeptNode)
      #expect(node.type.rawValue == type)
      #expect(node.isBlock == false)
    }
  }

  @Test func aBlockThisBuildDoesNotKnowExportsUnchanged() throws {
    let poll: JSONValue = .object([
      "type": .string("poll"), "version": .number(2), "question": .string("Ship it?"),
      "children": .array([.object(["type": .string("text"), "text": .string("x"), "version": .number(1)])]),
    ])
    let (editor, exported) = try roundTrip(SnapshotLoadingTests.document([poll]))
    #expect(exported["root"]?["children"]?[0] == poll)
    try editor.read {
      #expect(getRoot()?.getChildren().first is OpaqueNode)
    }
  }
}
