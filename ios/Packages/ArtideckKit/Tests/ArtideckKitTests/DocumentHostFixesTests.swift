@testable import ArtideckKit
import Foundation
import Testing

struct DocumentHostFixesTests {
  @Test func onlyThePagesMainFrameMayTalkToTheApp() {
    #expect(DocumentAsset.isPageFrame(scheme: "artideck-doc", host: "host", isMainFrame: true))
    #expect(!DocumentAsset.isPageFrame(scheme: "artideck-doc", host: "host", isMainFrame: false))
    #expect(!DocumentAsset.isPageFrame(scheme: "artideck-doc", host: "asset", isMainFrame: true))
    #expect(!DocumentAsset.isPageFrame(scheme: "https", host: "evil.example", isMainFrame: true))
  }

  @Test func reconnectIsAMessageOfItsOwn() {
    #expect(NativeMessage.reconnect.json == ["type": "reconnect"])
  }

  @Test func theKeptLiveCopyWinsOnlyWhenItIsNotOlderThanThePublishedOne() {
    let published = Date(timeIntervalSince1970: 1_000)
    let saved = CachedLiveDocument(lineage: "L", snapshot: Data([1]), savedAt: Date(timeIntervalSince1970: 2_000))
    let older = CachedLiveDocument(lineage: "L", snapshot: Data([1]), savedAt: Date(timeIntervalSince1970: 500))
    let state: JSONValue = ["root": [:]]
    #expect(HostView.Content.choose(live: true, saved: saved, publishedAt: published, state: state) == .kept(lineage: "L", snapshot: "AQ=="))
    #expect(HostView.Content.choose(live: true, saved: older, publishedAt: published, state: state) == .published(state: state))
    #expect(HostView.Content.choose(live: false, saved: saved, publishedAt: published, state: state) == .published(state: state))
    #expect(HostView.Content.choose(live: true, saved: nil, publishedAt: nil, state: nil) == .waiting)
    #expect(HostView.Content.choose(live: true, saved: older, publishedAt: nil, state: nil) == .kept(lineage: "L", snapshot: "AQ=="))
  }

  @Test func aSignedOutViewerWithNothingToShowIsAskedToSignIn() {
    #expect(HostView.Content.waiting.asksForSignIn(signedIn: false))
    #expect(!HostView.Content.waiting.asksForSignIn(signedIn: true))
    #expect(!HostView.Content.published(state: .null).asksForSignIn(signedIn: false))
  }

  @Test func theWaitingNoticeCoversThePageOnlyWhenNothingCanShow() {
    #expect(HostView.Content.waiting.coversPage(.offline))
    #expect(HostView.Content.waiting.coversPage(.refused(.full)))
    #expect(!HostView.Content.waiting.coversPage(.readOnly(.updateApp)), "a hub on another format still shows the document read-only")
    #expect(!HostView.Content.waiting.coversPage(.editing(machine: nil)))
    #expect(!HostView.Content.waiting.coversPage(.connecting))
    #expect(!HostView.Content.published(state: .null).coversPage(.offline))
  }

  @Test func aTableCellHoldingTextDirectlyReadsAsAParagraph() {
    let state = try! JSONDecoder().decode(JSONValue.self, from: Data(#"""
      {"root":{"type":"root","children":[{"type":"table","children":[{"type":"tablerow","children":[
        {"type":"tablecell","headerState":1,"children":[{"type":"text","text":"裁定","format":0}]},
        {"type":"tablecell","headerState":0,"children":[{"type":"text","text":"原","format":1},{"type":"linebreak"},{"type":"text","text":"因","format":0}]}]}]}]}}
      """#.utf8))
    #expect(RichBlocks.parse(state) == [.table([[
      RichCell(header: true, blocks: [.paragraph([.text("裁定", [])])]),
      RichCell(header: false, blocks: [.paragraph([.text("原", [.bold]), .lineBreak, .text("因", [])])]),
    ]])])
  }

  @Test func inlineColourComesThroughFromTheTextStyle() {
    let state = try! JSONDecoder().decode(JSONValue.self, from: Data(#"""
      {"root":{"type":"root","children":[{"type":"paragraph","children":[
        {"type":"text","text":"红","format":0,"style":"color: color-mix(in oklab, #ef4444 75%, var(--rc-text, #171717));"},
        {"type":"text","text":"底","format":1,"style":"background-color: #fde68a;"},
        {"type":"text","text":"无","format":0,"style":""}]}]}}
      """#.utf8))
    #expect(RichBlocks.parse(state) == [.paragraph([
      .text("红", [], color: "#ef4444"),
      .text("底", [.bold], background: "#fde68a"),
      .text("无", []),
    ])])
  }
}
