@testable import ArtideckKit
import Foundation
import Testing

@MainActor
struct ArtboardFeedTests {
  let clock = ManualClock()

  func settle() async {
    for _ in 0..<40 { await Task.yield() }
  }

  func reply(_ socket: FakeSocket, rid: Int, _ data: JSONValue) throws {
    let frame: JSONValue = ["t": "reply", "rid": .number(Double(rid)), "body": ["ok": true, "data": data]]
    socket.receive(String(decoding: try frame.data(), as: UTF8.self))
  }

  func event(_ socket: FakeSocket, _ body: JSONValue) throws {
    let frame: JSONValue = ["t": "event", "body": body]
    socket.receive(String(decoding: try frame.data(), as: UTF8.self))
  }

  func meta(contentBase: JSONValue) throws -> JSONValue {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    guard case .object(var object)? = board["payload"] else { throw CancellationError() }
    object["contentBase"] = contentBase
    object["comments"] = ["threads": [["id": "t1", "anchor": ["page": "r2", "board": "card-a", "x": 1, "y": 2], "status": "open", "statusAt": "2026-12-05T09:00:00.000Z", "messages": [["id": "m1", "author": "human", "text": "淡", "at": "2026-12-05T09:00:00.000Z"]]]]]
    object["staleThreads"] = ["t1"]
    object["listening"] = true
    return .object(object)
  }

  func live() -> (ArtboardFeed, () -> FakeSocket?) {
    var sockets: [FakeSocket] = []
    let connection = RelayConnection(policy: nil, scheduler: clock, now: { [clock] in clock.now }) {
      let socket = FakeSocket()
      sockets.append(socket)
      return socket
    }
    let feed = ArtboardFeed(connection: connection, liveContentBase: { "https://content.artideck.dev/live/9999999999.sig/" })
    return (feed, { sockets.last })
  }

  @Test func loadsTheBoardWhenTheComputerComesOnline() async throws {
    let (feed, socket) = live()
    var loads: [ArtboardLoad] = []
    feed.onLoad = { loads.append($0) }
    feed.start()
    let current = try #require(socket())
    current.opened()
    current.receive(#"{"t":"presence","online":true}"#)
    await settle()
    #expect(current.requests.last?["body"] == ["op": "meta"])
    try reply(current, rid: 1, meta(contentBase: "/c/ab12/"))
    await settle()
    let load = try #require(loads.first)
    #expect(load.contentBase == "https://content.artideck.dev/live/9999999999.sig/")
    #expect(load.payload.canvas.boards["card-a"] != nil)
    #expect(load.comments?.threads.map(\.id) == ["t1"])
    #expect(load.comments?.stale == ["t1"])
    #expect(load.comments?.listening == true)
  }

  @Test func keepsTheHubsOwnContentAddress() async throws {
    let (feed, socket) = live()
    feed.start()
    let open = try #require(socket())
    open.opened()
    let task = Task { try await feed.load() }
    await settle()
    try reply(open, rid: 1, meta(contentBase: "http://127.0.0.1:27319/c/abc/"))
    let load = try await task.value
    #expect(load.contentBase == "http://127.0.0.1:27319/c/abc/")
  }

  @Test func aChangeEventLoadsTheBoardAgain() async throws {
    let (feed, socket) = live()
    var loads = 0
    feed.onLoad = { _ in loads += 1 }
    feed.start()
    let current = try #require(socket())
    current.opened()
    try event(current, ["type": "change", "artifact": "artboard/abc"])
    await settle()
    #expect(current.requests.count == 1)
    try reply(current, rid: 1, meta(contentBase: "/c/x/"))
    await settle()
    #expect(loads == 1)
    try event(current, ["type": "change"])
    try event(current, ["type": "change"])
    await settle()
    #expect(current.requests.count == 2)
    try event(current, ["type": "change"])
    await settle()
    #expect(current.requests.count == 2)
    try reply(current, rid: 2, meta(contentBase: "/c/x/"))
    await settle()
    #expect(current.requests.count == 3)
    try reply(current, rid: 3, meta(contentBase: "/c/x/"))
    await settle()
    #expect(current.requests.count == 3)
    #expect(loads == 3)
  }

  @Test func announcedThreadsReachTheBoard() async throws {
    let (feed, socket) = live()
    var received: [BoardComments] = []
    feed.onComments = { received.append($0) }
    feed.start()
    let current = try #require(socket())
    current.opened()
    try event(current, ["type": "board-comments", "artifact": "artboard/abc", "comments": ["threads": []], "stale": ["t2"]])
    try event(current, ["type": "board-comments", "comments": ["threads": "nope"]])
    try event(current, ["type": "doc-comments", "comments": ["threads": []]])
    await settle()
    #expect(received == [BoardComments(threads: [], stale: ["t2"], listening: false)])
  }

  @Test func aCommentReturnsTheBoardsThreads() async throws {
    let (feed, socket) = live()
    var received: [BoardComments] = []
    feed.onComments = { received.append($0) }
    feed.start()
    let current = try #require(socket())
    current.opened()
    let task = Task { try await feed.comment(.submit(page: "r2", round: "r2-title", submit: true)) }
    await settle()
    #expect(current.requests.last?["body"]?["op"] == "comment")
    #expect(current.requests.last?["body"]?["comment"]?["anchor"]?["submit"] == true)
    try reply(current, rid: 1, ["comments": ["threads": []], "stale": [], "listening": true])
    let comments = try await task.value
    #expect(comments.listening)
    #expect(received == [comments])
  }

  @Test func aMalformedMetaFails() async throws {
    let (feed, socket) = live()
    feed.start()
    let current = try #require(socket())
    current.opened()
    let task = Task { try await feed.load() }
    await settle()
    try reply(current, rid: 1, ["canvas": "nope"])
    await #expect(throws: (any Error).self) { try await task.value }
  }
}
