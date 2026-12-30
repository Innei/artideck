@testable import ArtideckKit
import Foundation
import Testing

struct DocumentHostTests {
  @Test func thePagesLiveStatusReadsAsTheCapsulesStatus() {
    #expect(LiveHostStatus(online: true, canEdit: true, block: nil, hubVersion: "2.3.28", machine: "Studio", rejected: nil).liveStatus == .editing(machine: "Studio"))
    #expect(LiveHostStatus(online: true, canEdit: false, block: .updateApp, hubVersion: "2.5.0", machine: nil, rejected: nil).liveStatus == .readOnly(.updateApp))
    #expect(LiveHostStatus(online: true, canEdit: false, block: .updateComputer, hubVersion: "1.0.0", machine: nil, rejected: nil).liveStatus == .readOnly(.updateComputer))
    #expect(LiveHostStatus(online: false, canEdit: false, block: nil, hubVersion: nil, machine: nil, rejected: nil).liveStatus == .offline)
    #expect(LiveHostStatus(online: false, canEdit: false, block: nil, hubVersion: nil, machine: nil, rejected: "full").liveStatus == .refused(.full))
  }

  @Test func theLiveStatusMessageCarriesMachineAndRejection() {
    let value = try! JSONDecoder().decode(
      JSONValue.self,
      from: Data(#"{"type":"live-status","online":false,"canEdit":false,"block":null,"hubVersion":null,"machine":"Studio","rejected":"paused"}"#.utf8)
    )
    #expect(PageMessage(value) == .liveStatus(LiveHostStatus(online: false, canEdit: false, block: nil, hubVersion: nil, machine: "Studio", rejected: "paused")))
  }

  @Test func aViewWaitingForTheHubWithPagesAndALiveCopy() {
    let view = HostView(
      id: "d1",
      contentBase: URL(string: "artideck-doc://asset/content.artideck.dev/c/1/")!,
      content: .waiting,
      live: HostView.Live(url: URL(string: "wss://artideck.dev/api/relay/a/d1?reject=close")!, contentBase: URL(string: "artideck-doc://asset/live.artideck.dev/d1/")!),
      pages: HostView.Pages(origin: URL(string: "https://artideck.dev")!, tree: [["page": "index"]])
    )
    let json = NativeMessage.load(view).json["view"]
    #expect(json?["mode"]?.string == "waiting")
    #expect(json?["live"]?["contentBase"]?.string == "artideck-doc://asset/live.artideck.dev/d1/")
    #expect(json?["pages"]?["origin"]?.string == "https://artideck.dev")
    #expect(json?["pages"]?["tree"]?[0]?["page"]?.string == "index")
  }

  @Test func aCommentKeepsTheWholeAnchorThePageGave() {
    let anchor: JSONValue = ["blockId": "b1", "blockIds": ["b1", "b2"], "textRanges": [["blockId": "b1", "start": 0, "end": 4]], "quote": "四个脚本"]
    let post = CommentPost.createAt(anchor: anchor, text: "能合并吗")
    let hub = post.hubOp(onPage: "brief")
    #expect(hub?["op"]?.string == "create")
    #expect(hub?["blockIds"] == ["b1", "b2"])
    #expect(hub?["textRanges"]?[0]?["end"]?.number == 4)
    #expect(hub?["quote"]?.string == "四个脚本")
    #expect(hub?["text"]?.string == "能合并吗")
    #expect(hub?["page"]?.string == "brief")
    let cloud = post.body(onPage: "brief")
    #expect(cloud["op"]?.string == "create")
    #expect(cloud["anchor"]?["blockIds"] == ["b1", "b2"])
    #expect(cloud["anchor"]?["page"]?.string == "brief")
    #expect(cloud["text"]?.string == "能合并吗")
    #expect(post.body(onPage: nil)["anchor"]?["page"] == nil)
  }

  @Test func theCommentsGoBackToThePageAsAFile() throws {
    let page = try JSONDecoder().decode(CommentsPage.self, from: Data(#"""
    {"threads":[{"id":"t1","anchor":{"blockId":"b1","quote":"q"},"status":"open","statusAt":"2026-12-31T00:00:00Z",
      "messages":[{"id":"m1","author":"agent","name":"Claude","text":"hi","at":"2026-12-31T00:00:00Z"}]}],
     "signedIn":true,"canComment":true,"canRemove":false}
    """#.utf8))
    let file = page.file
    #expect(file["version"]?.number == 1)
    #expect(file["threads"]?[0]?["id"]?.string == "t1")
    #expect(file["threads"]?[0]?["anchor"]?["blockId"]?.string == "b1")
    #expect(file["threads"]?[0]?["messages"]?[0]?["author"]?.string == "agent")
    #expect(file["threads"]?[0]?["messages"]?[0]?["text"]?.string == "hi")
    #expect(CommentsPage.live(file) == CommentsPage(threads: page.threads, signedIn: true, canComment: true, canRemove: true))
  }
}
