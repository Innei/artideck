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
    let remove = CommentPost.hubDelete(threadId: "t1", messageId: "m2")
    #expect(remove == ["op": "delete", "threadId": "t1", "messageId": "m2"])
    if let exchange = ProcessInfo.processInfo.environment["HUB_COMMENT_OPS"] {
      let ops: JSONValue = .array([create, reply, remove])
      try ops.data().write(to: URL(fileURLWithPath: exchange))
    }
  }

  @Test func answersOnADocumentThatWentOfflineAreRefusedInsteadOfGoingToCloud() {
    let answer = CommentPost.answer(ask: "owner", choices: ["cloud"], answer: nil)
    #expect(answer.route(live: true, openedLive: true) == .hub)
    #expect(answer.route(live: false, openedLive: true) == .refuse)
    #expect(answer.route(live: false, openedLive: false) == .cloud)
    #expect(CommentPost.submit.route(live: false, openedLive: false) == .refuse)
    #expect(CommentPost.create(blockId: "b1", quote: "", text: "hi").route(live: false, openedLive: true) == .cloud)
  }

  @Test func answersSubmitsAndWithdrawsBecomeHubAskOps() throws {
    let single = try #require(CommentPost.answer(ask: "a", choices: ["x"], answer: nil, text: "X").hubOp)
    #expect(single == ["op": "create", "blockId": "*", "quote": "", "ask": "a", "choice": "x", "answer": .null, "text": "X"])
    let several = try #require(CommentPost.answer(ask: "a", choices: ["x", "y"], answer: "only weekdays", text: "only weekdays").hubOp)
    #expect(several["choice"] == ["x", "y"] && several["answer"] == "only weekdays")
    let cleared = try #require(CommentPost.answer(ask: "a", choices: [], answer: nil, text: "—").hubOp)
    #expect(cleared["choice"] == .null && cleared["answer"] == .null)
    #expect(CommentPost.submit.hubOp == ["op": "create", "blockId": "*", "quote": "", "submit": true, "text": "Submitted the answers"])
    #expect(CommentPost.withdraw.hubOp == ["op": "create", "blockId": "*", "quote": "", "submit": false, "text": "Withdrew the submit"])  }

  @Test func threadsAreResolvedAndReopenedOnlyThroughTheLiveHub() {
    #expect(CommentPost.resolve(threadId: "t1").hubOp == ["op": "resolve", "threadId": "t1"])
    #expect(CommentPost.reopen(threadId: "t1").hubOp == ["op": "reopen", "threadId": "t1"])
    #expect(CommentPost.resolve(threadId: "t1").route(live: true, openedLive: true) == .hub)
    #expect(CommentPost.resolve(threadId: "t1").route(live: false, openedLive: false) == .refuse)
    #expect(CommentPost.reopen(threadId: "t1").route(live: false, openedLive: true) == .refuse)
  }
}
