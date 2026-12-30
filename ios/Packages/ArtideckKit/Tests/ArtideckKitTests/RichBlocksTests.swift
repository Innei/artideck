@testable import ArtideckKit
import Foundation
import Testing

struct RichBlocksTests {
  private func state(_ children: String) -> JSONValue {
    try! JSONDecoder().decode(JSONValue.self, from: Data(#"{"root":{"type":"root","children":[\#(children)]}}"#.utf8))
  }

  private func text(_ value: String, format: Int = 0) -> String {
    #"{"type":"text","text":"\#(value)","format":\#(format)}"#
  }

  @Test func paragraphsKeepTheirFormatsLinksAndBreaks() {
    let blocks = RichBlocks.parse(state(#"""
      {"type":"paragraph","children":[\#(text("粗", format: 1)),\#(text("code", format: 16)),{"type":"linebreak"},
        {"type":"link","url":"https://artideck.dev","children":[\#(text("链接"))]}]}
      """#))
    #expect(blocks == [.paragraph([
      .text("粗", [.bold]), .text("code", [.code]), .lineBreak, .link(URL(string: "https://artideck.dev")!, [.text("链接", [])]),
    ])])
  }

  @Test func listsNestAndKnowTheirKind() {
    let blocks = RichBlocks.parse(state(#"""
      {"type":"list","listType":"number","start":3,"children":[
        {"type":"listitem","children":[\#(text("一"))]},
        {"type":"listitem","children":[{"type":"list","listType":"check","start":1,"children":[
          {"type":"listitem","checked":true,"children":[\#(text("做完"))]}]}]}]}
      """#))
    #expect(blocks == [.list(RichList(kind: .number, start: 3, items: [
      RichListItem(checked: nil, inlines: [.text("一", [])], children: []),
      RichListItem(checked: nil, inlines: [], children: [RichList(kind: .check, start: 1, items: [
        RichListItem(checked: true, inlines: [.text("做完", [])], children: []),
      ])]),
    ]))])
  }

  @Test func tablesCodeImagesAlertsDetailsAndSteps() {
    let blocks = RichBlocks.parse(state(#"""
      {"type":"table","children":[{"type":"tablerow","children":[
        {"type":"tablecell","headerState":1,"children":[{"type":"paragraph","children":[\#(text("列"))]}]},
        {"type":"tablecell","headerState":0,"children":[{"type":"paragraph","children":[\#(text("值", format: 16))]}]}]}]},
      {"type":"code-block","code":"swift test","language":"bash"},
      {"type":"image","src":"evidence/shot.png","altText":"截图","caption":"首页"},
      {"type":"alert-quote","alertType":"warning","content":{"root":{"type":"root","children":[{"type":"paragraph","children":[\#(text("注意"))]}]}}},
      {"type":"details","summary":"原始输出","open":false,"children":[{"type":"paragraph","children":[\#(text("里面"))]}]},
      {"type":"steps","steps":[{"id":"s1","title":"打开","content":{"root":{"type":"root","children":[{"type":"paragraph","children":[\#(text("点链接"))]}]}}}]}
      """#))
    #expect(blocks == [
      .table([[RichCell(header: true, blocks: [.paragraph([.text("列", [])])]), RichCell(header: false, blocks: [.paragraph([.text("值", [.code])])])]]),
      .code(language: "bash", text: "swift test"),
      .image(src: "evidence/shot.png", alt: "截图", caption: "首页"),
      .alert(kind: "warning", blocks: [.paragraph([.text("注意", [])])]),
      .details(summary: "原始输出", open: false, blocks: [.paragraph([.text("里面", [])])]),
      .steps([RichStep(title: "打开", blocks: [.paragraph([.text("点链接", [])])])]),
    ])
  }

  @Test func aBlockItDoesNotDrawKeepsItsText() {
    let blocks = RichBlocks.parse(state(#"""
      {"type":"mermaid","diagram":"flowchart LR\na-->b"},
      {"type":"quote","children":[{"type":"paragraph","children":[\#(text("引"))]}]},
      {"type":"horizontalrule"}
      """#))
    #expect(blocks == [.unsupported(type: "mermaid", text: "flowchart LR\na-->b"), .quote([.paragraph([.text("引", [])])]), .rule])
  }

  @Test func theVerifyFixtureParsesWithoutLosingTables() throws {
    let payload = try JSONDecoder().decode(JSONValue.self, from: fixture("verify-payload.json"))
    let rich = payload["payload"]?["rich"] ?? payload["rich"]
    let states = (rich?.object ?? [:]).values.flatMap { $0.array ?? [] }
    let blocks = states.flatMap(RichBlocks.parse)
    #expect(blocks.contains { if case .table = $0 { true } else { false } })
    #expect(!blocks.contains { if case .unsupported = $0 { true } else { false } })
  }
}
