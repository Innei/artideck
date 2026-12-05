import ArtideckKit
@testable import ArtideckDocument
import Foundation
import Lexical
import Loro
import LoroBinding
import Testing

@MainActor
final class FakeLiveTransport: LiveDocumentTransport {
  var current: LiveDocumentState
  var updates: [Data] = []
  var failing = false
  var reads = 0

  init(_ current: LiveDocumentState) {
    self.current = current
  }

  func state() async throws -> LiveDocumentState {
    reads += 1
    return current
  }

  func update(_ bytes: Data) async throws {
    if failing { throw URLError(.notConnectedToInternet) }
    updates.append(bytes)
  }
}

@MainActor
struct LiveSyncTests {
  private let clock = ManualScheduler()

  private func seed() throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "loro-seed", withExtension: "bin", subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
  }

  private func live(lineage: String? = nil) throws -> (Editor, LoroBinding, LiveSync, FakeLiveTransport) {
    let bytes = try seed()
    let doc = LoroDoc()
    _ = try doc.import(bytes: bytes)
    let editor = DocumentEditor.headless()
    let binding = try LoroBinding(editor: editor, doc: doc, codec: DocumentEditor.loroCodec(contentBase: nil))
    let transport = FakeLiveTransport(LiveDocumentState(lineage: lineage ?? binding.lineage ?? "", snapshot: bytes))
    let sync = LiveSync(binding: binding, transport: transport, scheduler: clock)
    return (editor, binding, sync, transport)
  }

  private func reader() throws -> (Editor, LoroBinding) {
    let doc = LoroDoc()
    _ = try doc.import(bytes: seed())
    let editor = DocumentEditor.headless()
    return (editor, try LoroBinding(editor: editor, doc: doc, codec: DocumentEditor.loroCodec(contentBase: nil)))
  }

  private func type(_ suffix: String, into editor: Editor) throws {
    try editor.update {
      let root = try #require(getRoot())
      let text = try #require(firstText(root.getChildren()[1]))
      try text.setText(text.getTextPart() + suffix)
    }
  }

  private func firstText(_ node: Node) -> TextNode? {
    if let text = node as? TextNode { return text }
    return (node as? ElementNode)?.getChildren().lazy.compactMap(firstText).first
  }

  private func introText(_ editor: Editor) throws -> String {
    var text = ""
    try editor.read { text = getRoot()?.getChildren()[1].getTextContent() ?? "" }
    return text
  }

  @Test func editsMadeWithinOneBatchLeaveAsOneUpdate() async throws {
    let (editor, binding, sync, transport) = try live()
    sync.start()
    await settle()
    try type("一", into: editor)
    try type("二", into: editor)
    await settle()
    #expect(transport.updates.isEmpty)
    clock.advance(LiveSync.batch)
    await settle()
    #expect(transport.updates.count == 1)
    let (other, otherBinding) = try reader()
    try otherBinding.import(try #require(transport.updates.first))
    #expect(try introText(other).contains("一二"))
    sync.dispose()
    binding.dispose()
  }

  @Test func closingSendsWhatTheBatchStillHeld() async throws {
    let (editor, binding, sync, transport) = try live()
    sync.start()
    await settle()
    try type("离开前", into: editor)
    await sync.close()
    #expect(transport.updates.count == 1)
    let (other, otherBinding) = try reader()
    try otherBinding.import(try #require(transport.updates.first))
    #expect(try introText(other).contains("离开前"))
    clock.advance(LiveSync.batch)
    await settle()
    #expect(transport.updates.count == 1)
    binding.dispose()
  }

  @Test func closingWithNothingNewSendsNothing() async throws {
    let (_, binding, sync, transport) = try live()
    sync.start()
    await settle()
    await sync.close()
    #expect(transport.updates.isEmpty)
    binding.dispose()
  }

  @Test func aFailedSendRetriesAndResendsEverythingOnceTheHubAnswers() async throws {
    let (editor, binding, sync, transport) = try live()
    var offline: [Bool] = []
    sync.onOffline = { offline.append($0) }
    sync.start()
    await settle()
    transport.failing = true
    try type("离线", into: editor)
    clock.advance(LiveSync.batch)
    await settle()
    #expect(transport.updates.isEmpty)
    #expect(offline == [true])
    #expect(clock.waiting == [LiveSync.retry])
    transport.failing = false
    clock.advance(LiveSync.retry)
    await settle()
    #expect(transport.reads == 2)
    clock.advance(LiveSync.batch)
    await settle()
    #expect(transport.updates.count == 1)
    #expect(offline == [true, false])
    let (other, otherBinding) = try reader()
    try otherBinding.import(try #require(transport.updates.first))
    #expect(try introText(other).contains("离线"))
    sync.dispose()
    binding.dispose()
  }

  @Test func aSnapshotFromAnotherLineageAsksForAReloadInsteadOfMerging() async throws {
    let (editor, binding, sync, _) = try live(lineage: "0@999")
    var reloads = 0
    sync.onLineageChanged = { reloads += 1 }
    let before = try introText(editor)
    sync.start()
    await settle()
    #expect(reloads == 1)
    #expect(try introText(editor) == before)
    sync.dispose()
    binding.dispose()
  }

  @Test func anUpdateTheHubPushesShowsInTheEditor() throws {
    let (editor, binding, sync, _) = try live()
    let url = try #require(Bundle.module.url(forResource: "loro-js-edit", withExtension: "bin", subdirectory: "Fixtures"))
    sync.received(try Data(contentsOf: url))
    #expect(try introText(editor).isEmpty == false)
    var root: JSONValue = .null
    root = try #require(DocumentEditor.export(editor)["root"])
    let expectedURL = try #require(Bundle.module.url(forResource: "loro-js-edit", withExtension: "json", subdirectory: "Fixtures"))
    let expected = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: expectedURL))
    #expect(LoroBindingTests.comparable(root) == LoroBindingTests.comparable(expected))
    sync.dispose()
    binding.dispose()
  }
}
