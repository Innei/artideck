import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import Loro
@testable import LoroBinding
import Testing

@MainActor
struct LoroBindingTests {
  private static let contentBase = URL(string: "https://content.artideck.dev/c/x/1/")

  nonisolated static func comparable(_ json: JSONValue) -> JSONValue {
    guard case .object(var fields) = json else { return json }
    if case .array(let children) = fields["children"] {
      fields["textFormat"] = nil
      fields["textStyle"] = nil
      fields["children"] = .array(children.map(comparable))
    }
    if fields["type"]?.string == "listitem" { fields["value"] = nil }
    return .object(fields)
  }

  private func fixture(_ name: String, _ ext: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
  }

  private func expected(_ name: String) throws -> JSONValue {
    Self.comparable(try JSONDecoder().decode(JSONValue.self, from: fixture(name, "json")))
  }

  private func bound(_ bytes: Data? = nil, commitMessage: String? = nil) throws -> (LoroDoc, Editor, LoroBinding) {
    let doc = LoroDoc()
    doc.setRecordTimestamp(record: true)
    if let bytes { _ = try doc.import(bytes: bytes) }
    let editor = DocumentEditor.headless()
    let binding = try LoroBinding(
      editor: editor, doc: doc, codec: DocumentEditor.loroCodec(contentBase: Self.contentBase), commitMessage: commitMessage
    )
    binding.onError = { Issue.record($0) }
    return (doc, editor, binding)
  }

  private func root(_ editor: Editor) throws -> JSONValue {
    try #require(DocumentEditor.export(editor)["root"])
  }

  private func blockKeys(_ editor: Editor) throws -> [NodeKey] {
    var keys: [NodeKey] = []
    try editor.read { keys = getRoot()?.getChildren().map { $0.getKey() } ?? [] }
    return keys
  }

  private func firstText(in node: Node) -> TextNode? {
    if let text = node as? TextNode { return text }
    return (node as? ElementNode)?.getChildren().lazy.compactMap(firstText).first
  }

  @Test func aSnapshotWrittenByTheWebReadsAsTheDocumentTheWebHad() throws {
    let (_, editor, _) = try bound(fixture("loro-seed", "bin"))
    #expect(Self.comparable(try root(editor)) == (try expected("loro-seed")))
  }

  @Test func anUpdateFromTheWebLandsOnTheNodesAlreadyOnScreen() throws {
    let (_, editor, binding) = try bound(fixture("loro-seed", "bin"))
    let before = try blockKeys(editor)
    try binding.import(fixture("loro-js-edit", "bin"))
    #expect(Self.comparable(try root(editor)) == (try expected("loro-js-edit")))
    let after = try blockKeys(editor)
    try #require(after.count == before.count)
    #expect(after[0] == before[0])
    #expect(after[2] == before[1])
    #expect(after[3] == before[3])
    #expect(Set(after).contains(before[2]) == false)
  }

  @Test func anEditMadeHereReadsTheSameOnAnotherPeer() throws {
    let seed = try fixture("loro-seed", "bin")
    let (doc, editor, binding) = try bound(seed)
    try doc.setPeerId(peer: 2)
    let from = doc.oplogVv()
    try editor.update {
      let root = try #require(getRoot())
      let text = try #require(firstText(in: root.getChildren()[1]))
      try text.setText(text.getTextPart() + "（Swift 编辑）")
      try root.getChildren()[2].remove()
      let added = createParagraphNode()
      try added.append([createTextNode(text: "Swift 新增的一段")])
      try root.getChildren()[0].insertAfter(nodeToInsert: added)
    }
    let update = try doc.export(mode: .updates(from: from))
    let written = try root(editor)
    let blocks = try #require(written["children"]?.array)
    #expect(blocks.count == (try expected("loro-seed"))["children"]?.array?.count)
    #expect(blocks[1]["children"]?[0]?["text"] == .string("Swift 新增的一段"))
    #expect(blocks[2]["children"]?[0]?["text"]?.string?.hasSuffix("（Swift 编辑）") == true)

    #expect(binding.id(of: try blockKeys(editor)[1]) != nil)

    let (_, other, reader) = try bound(seed)
    try reader.import(update)
    #expect(Self.comparable(try root(other)) == Self.comparable(written))

    if let exchange = ProcessInfo.processInfo.environment["LORO_EXCHANGE"] {
      let dir = URL(fileURLWithPath: exchange)
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      try update.write(to: dir.appendingPathComponent("swift-edit.bin"))
      try JSONEncoder().encode(written).write(to: dir.appendingPathComponent("swift-edit.json"))
    }
  }

  @Test func blocksThisAppOnlyKeepsReadWholeAndSurviveAnEditBesideThem() throws {
    let seed = try fixture("loro-blocks", "bin")
    let (doc, editor, binding) = try bound(seed)
    let web = try expected("loro-blocks")
    #expect(Self.comparable(try root(editor)) == web)

    let from = doc.oplogVv()
    var removed = 0
    try editor.update {
      let root = try #require(getRoot())
      let heading = try #require(firstText(in: root.getChildren()[0]))
      try heading.setText("Edited beside kept blocks")
      removed = try #require(root.getChildren().firstIndex { $0.type.rawValue == "mermaid" })
      try root.getChildren()[removed].remove()
    }
    let (_, other, reader) = try bound(seed)
    try reader.import(doc.export(mode: .updates(from: from)))
    var blocks = try #require(web["children"]?.array)
    blocks.remove(at: removed)
    let read = try #require(Self.comparable(try root(other))["children"]?.array)
    #expect(read.count == blocks.count)
    #expect(Array(read.dropFirst()) == Array(blocks.dropFirst()))
    #expect(read.first?["children"]?[0]?["text"] == .string("Edited beside kept blocks"))
    binding.dispose()
  }

  @Test func aChangeAnAgentCommittedJustNowIsReportedAsLive() throws {
    let seed = try fixture("loro-seed", "bin")
    for (message, live) in [("agent:claude", true), (nil, false)] as [(String?, Bool)] {
      let (doc, editor, writer) = try bound(seed, commitMessage: message)
      try doc.setPeerId(peer: 3)
      let from = doc.oplogVv()
      try editor.update {
        let root = try #require(getRoot())
        let text = try #require(firstText(in: root.getChildren()[1]))
        try text.setText("agent typed this")
      }
      let (_, _, reader) = try bound(seed)
      #expect(try reader.import(doc.export(mode: .updates(from: from))) == live)
      writer.dispose()
    }
  }

  @Test(arguments: [
    ("hello", "hello world", 5, 5),
    ("abc", "aXbc", 2, 3),
    ("abcdef", "abef", 3, 2),
    ("a😀b", "😀a😀b", 3, 5),
  ])
  func aCaretOffsetFollowsTheTextAroundIt(previous: String, next: String, offset: Int, expected: Int) {
    #expect(transformOffset(previous, next, offset) == expected)
  }
}
