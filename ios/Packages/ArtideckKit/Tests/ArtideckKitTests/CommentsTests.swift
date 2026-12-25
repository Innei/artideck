@testable import ArtideckKit
import Foundation
import Testing

struct CommentsTests {
  let link = ArtifactLink(id: "abc123", key: "k_share")

  @Test func aThreadStartedOnAPageSaysWhichPage() async throws {
    let transport = StubTransport([(200, #"{"id":"t9"}"#.data(using: .utf8)!), (200, #"{"id":"t10"}"#.data(using: .utf8)!)])
    let client = CloudClient(transport: transport, token: { "tok" })
    try await client.postComment(.create(blockId: "b1", quote: "q", text: "x"), on: link.onPage("brief"))
    try await client.postComment(.create(blockId: "b1", quote: "q", text: "x"), on: link.onPage("index"))
    let bodies = transport.requests.compactMap { $0.httpBody.flatMap { try? JSONDecoder().decode(JSONValue.self, from: $0) } }
    #expect(bodies[0]["anchor"] == ["blockId": "b1", "quote": "q", "page": "brief"])
    #expect(bodies[1]["anchor"] == ["blockId": "b1", "quote": "q"])
    #expect(transport.requests[0].url?.absoluteString == "https://artideck.dev/api/a/abc123/comments?key=k_share")
  }

  @Test func aHubThreadStartedOnAPageSaysWhichPageAndRepliesDoNot() {
    #expect(CommentPost.create(blockId: "b", quote: "", text: "x").hubOp(onPage: "brief") == ["op": "create", "blockId": "b", "quote": "", "text": "x", "page": "brief"])
    #expect(CommentPost.create(blockId: "b", quote: "", text: "x").hubOp(onPage: "index") == ["op": "create", "blockId": "b", "quote": "", "text": "x"])
    #expect(CommentPost.submit.hubOp(onPage: "brief")?["page"] == "brief")
    #expect(CommentPost.reply(threadId: "t", text: "y").hubOp(onPage: "brief") == ["op": "reply", "threadId": "t", "text": "y"])
  }

  @Test func aPageShowsTheThreadsOnItsBlocksAndThoseItWasLeftOn() {
    func thread(_ id: String, _ anchor: JSONValue) -> CommentThread {
      CommentThread(id: id, anchor: anchor, status: "open", statusAt: "", messages: [])
    }
    let all = CommentsPage(threads: [
      thread("home", ["blockId": "h1", "quote": ""]),
      thread("here", ["blockId": "b1", "quote": "", "page": "brief"]),
      thread("moved-here", ["blockId": "b2", "quote": ""]),
      thread("gone", ["blockId": "zz", "quote": "", "page": "brief"]),
      thread("elsewhere", ["blockId": "zz", "quote": "", "page": "batch"]),
      thread("answer", ["blockId": "*", "quote": "", "ask": "a1", "page": "brief"]),
    ], signedIn: true, canComment: true, canRemove: false)
    let brief = all.on(page: "brief", holds: { ["b1", "b2"].contains($0) })
    #expect(brief.threads.map(\.id) == ["here", "moved-here", "gone", "answer"])
    #expect(brief.canComment)
    // A thread left without a page is the home page's too: only the page it was left on is known.
    let home = all.on(page: "index", holds: { $0 == "h1" })
    #expect(home.threads.map(\.id) == ["home", "moved-here"])
  }

  @Test func readsThePageWithTheShareKey() async throws {
    let transport = StubTransport(status: 200, json: """
      {"threads":[
        {"id":"t1","anchor":{"blockId":"b1","quote":"Goal"},"status":"open","statusAt":"2026-12-05T06:00:00.000Z",
         "messages":[
           {"id":"m1","author":"human","name":"innei","avatar":"https://a/1.png","text":"Expand this","at":"2026-12-05T06:00:00.000Z"},
           {"id":"m2","author":"agent","name":"Claude","text":"Done","at":"2026-12-05T06:01:00.000Z","deleted":true}
         ]},
        {"id":"t2","anchor":{"blockId":"b2","quote":"","ask":"pick-one","choice":"a","answer":null,"remote":true},"status":"resolved","statusAt":"2026-12-05T07:00:00.000Z",
         "messages":[{"id":"m3","author":"human","text":"A","at":"2026-12-05T07:00:00.000Z"}]}
      ],"signedIn":true,"canComment":true,"canRemove":false}
      """)
    let client = CloudClient(transport: transport, token: { "tok" })
    let page = try await client.comments(link)

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments?key=k_share")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok")
    #expect(page.signedIn && page.canComment && !page.canRemove)
    #expect(page.threads.map(\.id) == ["t1", "t2"])
    let first = page.threads[0]
    #expect(first.blockId == "b1")
    #expect(first.quote == "Goal")
    #expect(first.ask == nil)
    #expect(!first.resolved)
    #expect(first.messages.map(\.deleted) == [false, true])
    #expect(first.messages[0].avatar == URL(string: "https://a/1.png"))
    #expect(first.messages[1].author == .agent)
    #expect(page.threads[1].ask == "pick-one")
    #expect(page.threads[1].resolved)
  }

  @Test func aSignedOutVisitorGetsAReadOnlyPage() async throws {
    let transport = StubTransport(status: 200, json: #"{"threads":[],"signedIn":false,"canComment":false}"#)
    let page = try await CloudClient(transport: transport, token: { nil }).comments(ArtifactLink(id: "abc123"))
    #expect(transport.requests.first?.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments")
    #expect(!page.signedIn && !page.canComment && !page.canRemove)
  }

  @Test func createAnchorsTheThreadToABlock() async throws {
    let body = try await posted(.create(blockId: "b1", quote: "Goal", text: "Why?"))
    #expect(body == ["op": "create", "anchor": ["blockId": "b1", "quote": "Goal"], "text": "Why?"])
  }

  @Test func replyNamesTheThread() async throws {
    let body = try await posted(.reply(threadId: "t1", text: "Agreed"))
    #expect(body == ["op": "reply", "threadId": "t1", "text": "Agreed"])
  }

  @Test func answerSendsTheChoiceOrTheWrittenAnswer() async throws {
    #expect(try await posted(.answer(ask: "pick-one", choices: ["a"], answer: nil)) == ["op": "answer", "ask": "pick-one", "choice": "a", "answer": nil])
    #expect(try await posted(.answer(ask: "pick-one", choices: [], answer: "Neither")) == ["op": "answer", "ask": "pick-one", "choice": nil, "answer": "Neither"])
  }

  @Test func answerSendsSeveralPicksWithANote() async throws {
    #expect(try await posted(.answer(ask: "notify", choices: ["email", "slack"], answer: "ops only")) == ["op": "answer", "ask": "notify", "choice": ["email", "slack"], "answer": "ops only"])
  }

  @Test func aThreadAnsweredWithSeveralPicksStillLoads() async throws {
    let transport = StubTransport(status: 200, json: """
      {"threads":[
        {"id":"t1","anchor":{"blockId":"b1","quote":"","ask":"notify","choice":["email","slack"],"answer":"ops","remote":true},"status":"open","statusAt":"2026-12-07T06:00:00.000Z",
         "messages":[{"id":"m1","author":"human","text":"ops","at":"2026-12-07T06:00:00.000Z"}]}
      ],"signedIn":true,"canComment":true}
      """)
    let page = try await CloudClient(transport: transport, token: { "tok" }).comments(link)
    #expect(page.threads.map(\.ask) == ["notify"])
  }

  @Test func removeEscapesTheIdsAndKeepsTheKey() async throws {
    let transport = StubTransport(status: 204, json: "")
    try await CloudClient(transport: transport, token: { "tok" }).removeComment(link, threadId: "t/1", messageId: "m 2")
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "DELETE")
    #expect(request.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments/t%2F1/m%202?key=k_share")
  }

  @Test func aRefusedPostSurfacesTheServerCode() async {
    let transport = StubTransport(status: 400, json: #"{"code":"comments_unsupported"}"#)
    let client = CloudClient(transport: transport, token: { "tok" })
    await #expect(throws: CloudError.server(status: 400, code: "comments_unsupported")) {
      try await client.postComment(.reply(threadId: "t1", text: "x"), on: link)
    }
  }

  private func posted(_ post: CommentPost) async throws -> JSONValue {
    let transport = StubTransport(status: 201, json: #"{"id":"new1"}"#)
    let id = try await CloudClient(transport: transport, token: { "tok" }).postComment(post, on: link)
    #expect(id == "new1")
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments?key=k_share")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    return try JSONDecoder().decode(JSONValue.self, from: try #require(request.httpBody))
  }

  @Test func aNewCommentOnABlockIsFoundAmongTheReloadedThreads() throws {
    let page = try JSONDecoder().decode(CommentsPage.self, from: Data("""
      {"threads":[
        {"id":"old","anchor":{"blockId":"b1","quote":""},"status":"open","statusAt":"2026-12-05T06:00:00.000Z",
         "messages":[{"id":"m1","author":"human","text":"first","at":"2026-12-05T06:00:00.000Z"}]},
        {"id":"other","anchor":{"blockId":"b9","quote":""},"status":"open","statusAt":"2026-12-05T06:02:00.000Z",
         "messages":[{"id":"m2","author":"agent","text":"meanwhile","at":"2026-12-05T06:02:00.000Z"}]},
        {"id":"mine","anchor":{"blockId":"b1","quote":"Goal"},"status":"open","statusAt":"2026-12-05T06:03:00.000Z",
         "messages":[{"id":"m3","author":"human","text":"new","at":"2026-12-05T06:03:00.000Z"}]}
      ],"signedIn":true,"canComment":true,"canRemove":false}
      """.utf8))
    #expect(page.thread(addedSince: ["old"], on: "b1")?.id == "mine")
    #expect(page.thread(addedSince: ["old", "mine"], on: "b1") == nil)
  }
}
