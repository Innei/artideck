@testable import ArtideckKit
import Foundation
import Testing

struct DocumentBridgeTests {
  private func page(_ json: String) -> PageMessage? {
    PageMessage(try! JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)))
  }

  @Test func readsWhatThePageSends() {
    #expect(page(#"{"type":"ready"}"#) == .ready)
    #expect(page(#"{"type":"state","lineage":"L1","snapshot":"AAE="}"#) == .state(lineage: "L1", snapshot: "AAE="))
    #expect(page(#"{"type":"open-thread","threadId":"t1"}"#) == .openThread("t1"))
    #expect(page(#"{"type":"open-list"}"#) == .openList)
    #expect(page(#"{"type":"open-url","url":"https://artideck.dev/a/x"}"#) == .openURL(URL(string: "https://artideck.dev/a/x")!))
    #expect(page(#"{"type":"need-ticket","rid":4}"#) == .needTicket(rid: 4))
    #expect(
      page(#"{"type":"fetch","rid":5,"path":"/api/a/d1/comments","method":"POST","body":"{}"}"#)
        == .fetch(rid: 5, path: "/api/a/d1/comments", method: "POST", body: "{}")
    )
    #expect(page(#"{"type":"threads","threads":[{"id":"t1","label":"“四个脚本”"}]}"#) == .threads([HostThread(id: "t1", label: "“四个脚本”")]))
    #expect(page(#"{"type":"outline","items":[{"id":"h0","level":2,"text":"Why"}]}"#) == .outline([DocumentHeading(id: "h0", level: 2, text: "Why")]))
    #expect(
      page(#"{"type":"live-status","online":true,"canEdit":false,"block":"update-app","hubVersion":"2.5.0"}"#)
        == .liveStatus(LiveHostStatus(online: true, canEdit: false, block: .updateApp, hubVersion: "2.5.0"))
    )
    #expect(page(#"{"type":"reply","rid":2,"ok":false,"error":"offline"}"#) == .reply(rid: 2, ok: false, data: nil, error: "offline"))
  }

  @Test func theCommentAnchorStaysAsThePageSentIt() {
    let anchor = #"{"blockId":"b1","blockIds":["b1","b2"],"textRanges":[{"blockId":"b1","start":0,"end":4}],"quote":"四个脚本"}"#
    guard case .comment(let value) = page(#"{"type":"comment","anchor":\#(anchor)}"#) else {
      Issue.record("not a comment")
      return
    }
    #expect(value == (try! JSONDecoder().decode(JSONValue.self, from: Data(anchor.utf8))))
  }

  @Test func ignoresWhatItDoesNotKnow() {
    #expect(page(#"{"type":"open-url","url":""}"#) == nil)
    #expect(page(#"{"type":"need-ticket"}"#) == nil)
    #expect(page(#"{"type":"mystery"}"#) == nil)
    #expect(page(#"["ready"]"#) == nil)
  }

  @Test func writesWhatThePageReads() throws {
    let view = HostView(
      id: "d1",
      page: "brief",
      contentBase: URL(string: "artideck-doc://asset/content.artideck.dev/c/ab/7/")!,
      content: .kept(lineage: "L1", snapshot: "AAE="),
      comments: nil,
      live: HostView.Live(url: URL(string: "wss://artideck.dev/api/relay/a/d1?reject=close")!, contentBase: URL(string: "artideck-doc://asset/content.artideck.dev/c/ab/7/")!)
    )
    let load = NativeMessage.load(view).json
    #expect(load["type"]?.string == "load")
    #expect(load["view"]?["mode"]?.string == "kept")
    #expect(load["view"]?["lineage"]?.string == "L1")
    #expect(load["view"]?["page"]?.string == "brief")
    #expect(load["view"]?["live"]?["url"]?.string == "wss://artideck.dev/api/relay/a/d1?reject=close")
    #expect(load["view"]?["contentBase"]?.string == "artideck-doc://asset/content.artideck.dev/c/ab/7/")
    let published = NativeMessage.load(HostView(id: "d1", contentBase: view.contentBase, content: .published(state: ["root": [:]]))).json
    #expect(published["view"]?["mode"]?.string == "published")
    #expect(published["view"]?["state"]?["root"] != nil)
    #expect(published["view"]?["live"] == nil)
    #expect(NativeMessage.reply(rid: 3, .success("t.k")).json == ["type": "reply", "rid": 3, "ok": true, "data": "t.k"])
    #expect(NativeMessage.reply(rid: 3, .failure("offline")).json == ["type": "reply", "rid": 3, "ok": false, "error": "offline"])
    #expect(NativeMessage.focus(blockId: "h2").json == ["type": "focus", "blockId": "h2"])
  }

  @Test func thePageMayOnlyPostThisDocumentsComments() {
    #expect(DocumentFetch.allowed(path: "/api/a/d1/comments", method: "POST", document: "d1"))
    #expect(!DocumentFetch.allowed(path: "/api/a/d2/comments", method: "POST", document: "d1"))
    #expect(!DocumentFetch.allowed(path: "/api/a/d1/comments", method: "DELETE", document: "d1"))
    #expect(!DocumentFetch.allowed(path: "/api/account/tokens", method: "POST", document: "d1"))
    #expect(!DocumentFetch.allowed(path: "/api/a/d1/comments/../../account", method: "POST", document: "d1"))
  }
}
