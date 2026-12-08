import ArtideckKit
import Foundation
import Testing

struct HubCommentsTests {
  @Test func theHubCommentsFileReadsAsAPageTheOwnerCanWriteTo() throws {
    let url = try #require(Bundle.module.url(forResource: "hub-comments", withExtension: "json", subdirectory: "Fixtures"))
    let file = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
    let page = try #require(CommentsPage.live(file))
    #expect(page.canComment && page.canRemove && page.signedIn)
    #expect(page.threads.map(\.id) == ["id1", "id5"])
    #expect(page.threads[0].resolved)
    #expect(page.threads[0].blockId == "b1")
    #expect(page.threads[0].quote == "Goal")
    #expect(page.threads[0].messages.map(\.author) == [.human, .agent, .human])
    #expect(page.threads[0].messages[1].name == "Claude")
    #expect(page.threads[1].visibleMessages.isEmpty)
  }

  @Test func aReplyWithoutAThreadsListIsNotAPage() {
    #expect(CommentsPage.live(["comments": "x"]) == nil)
    #expect(CommentsPage.live(nil) == nil)
  }

  @Test func appCommentsBecomeHubOpsWithTheAnchorAtTheTop() throws {
    let create = try #require(CommentPost.create(blockId: "b1", quote: "Goal", text: "Tighten").hubOp)
    #expect(create == ["op": "create", "blockId": "b1", "quote": "Goal", "text": "Tighten"])
    let reply = try #require(CommentPost.reply(threadId: "t1", text: "More").hubOp)
    #expect(reply == ["op": "reply", "threadId": "t1", "text": "More"])
    #expect(CommentPost.answer(ask: "a", choices: ["x"], answer: nil).hubOp == nil)
    let remove = CommentPost.hubDelete(threadId: "t1", messageId: "m2")
    #expect(remove == ["op": "delete", "threadId": "t1", "messageId": "m2"])
    if let exchange = ProcessInfo.processInfo.environment["HUB_COMMENT_OPS"] {
      let ops: JSONValue = .array([create, reply, remove])
      try ops.data().write(to: URL(fileURLWithPath: exchange))
    }
  }
}
