@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardOpsTests {
  private let payload: ArtboardPayload
  private let anchors: JSONValue

  init() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    payload = try #require(ArtboardPayload(json: raw))
    anchors = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard-anchors.json"))
  }

  private func anchor(of op: BoardOp) -> JSONValue? {
    if case .create(let anchor, _) = op { return anchor.json }
    return nil
  }

  @Test func anchorsABoxTheWayTheWebSketchDoes() throws {
    for item in anchors["boxes"]?.array ?? [] {
      let box = try #require(item["box"])
      let op = BoardOp.box(
        page: "r2",
        board: box["board"]?.string ?? "",
        box: BoardMarkBox(x: box["x"]?.number ?? 0, y: box["y"]?.number ?? 0, w: box["w"]?.number ?? 0, h: box["h"]?.number ?? 0),
        text: "这里"
      )
      #expect(anchor(of: op) == item["anchor"])
      let read = try #require(item["anchor"])
      #expect(BoardAnchor.read(read)?.json == item["anchor"])
    }
  }

  @Test func anchorsAPinTheWayTheWebClickDoes() throws {
    for item in anchors["pins"]?.array ?? [] {
      let pin = try #require(item["pin"])
      let op = BoardOp.pin(page: "r2", board: pin["board"]?.string ?? "", x: pin["x"]?.number ?? 0, y: pin["y"]?.number ?? 0, text: "看这里")
      #expect(anchor(of: op) == item["anchor"])
    }
  }

  @Test func choosingWritesTheGroupAtTheBoardCorner() throws {
    let board = try #require(payload.canvas.boards["card-c"])
    #expect(BoardOp.choose(board: board, group: "cards", picks: ["card-a", "card-c"]).hubOp == [
      "op": "create", "anchor": ["page": "r2", "x": 1440, "y": 1400, "group": "cards", "choice": ["card-a", "card-c"]], "text": "card-a, card-c",
    ])
    #expect(BoardOp.choose(board: board, group: "cards", picks: ["card-c"]).hubOp["anchor"]?["choice"] == "card-c")
    let cleared = BoardOp.choose(board: board, group: "cards", picks: [])
    #expect(cleared.hubOp["anchor"]?["choice"] == .null)
    #expect(cleared.hubOp["text"] == "Clear cards")
  }

  @Test func submittingAndWithdrawingNameTheRound() {
    #expect(BoardOp.submit(page: "r2", round: "r2-title", submit: true).hubOp == [
      "op": "create", "anchor": ["page": "r2", "x": 0, "y": 0, "round": "r2-title", "submit": true], "text": "Submit r2-title",
    ])
    #expect(BoardOp.submit(page: "r2", round: "r2-title", submit: false).hubOp["text"] == "Withdraw r2-title")
  }

  @Test func verdictsSitAtTheTopRightOfTheGroup() throws {
    let pass = try #require(BoardOp.verdict(.pass, group: "verify-cold", canvas: payload.canvas, page: "r2", text: "ignored"))
    #expect(pass.hubOp == ["op": "create", "anchor": ["page": "r2", "x": 1366, "y": 2100, "group": "verify-cold", "verdict": "pass"], "text": "Pass"])
    let reject = try #require(BoardOp.verdict(.reject, group: "verify-cold", canvas: payload.canvas, page: "r2", text: "按钮颜色不对"))
    #expect(reject.hubOp["text"] == "按钮颜色不对")
    #expect(reject.hubOp["anchor"]?["verdict"] == "reject")
    #expect(BoardOp.verdict(.pass, group: "missing", canvas: payload.canvas, page: "r2", text: "") == nil)
  }

  @Test func theRelayCarriesTheOpInsideAComment() {
    let op = BoardOp.delete(threadId: "t1", messageId: "m1")
    #expect(op.relayRequest == ["op": "comment", "comment": ["op": "delete", "threadId": "t1", "messageId": "m1"]])
  }

  @Test func cloudPostsCreatesAndDeletesByPath() async throws {
    let link = ArtifactLink(id: "abc123", key: "k_share")
    let transport = StubTransport([(201, Data(#"{"id":"t9"}"#.utf8)), (204, Data())])
    let client = CloudClient(transport: transport, token: { "tok" })
    try await client.send(BoardOp.submit(page: "r2", round: "r2-title", submit: true), on: link)
    try await client.send(BoardOp.delete(threadId: "t 1", messageId: "m1"), on: link)
    let post = try #require(transport.requests.first)
    #expect(post.httpMethod == "POST")
    #expect(post.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments?key=k_share")
    let body = try JSONDecoder().decode(JSONValue.self, from: try #require(post.httpBody))
    #expect(body["anchor"]?["submit"] == true)
    let delete = try #require(transport.requests.last)
    #expect(delete.httpMethod == "DELETE")
    #expect(delete.url?.absoluteString == "https://artideck.dev/api/a/abc123/comments/t%201/m1?key=k_share")
  }
}
