import Foundation

public struct BoardMarkBox: Equatable, Sendable {
  public var x: Double
  public var y: Double
  public var w: Double
  public var h: Double

  public init(x: Double, y: Double, w: Double, h: Double) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }
}

func jsRound(_ value: Double) -> Double { (value + 0.5).rounded(.down) }

public enum BoardOp: Equatable, Sendable {
  case create(anchor: BoardAnchor, text: String)
  case reply(threadId: String, text: String)
  case delete(threadId: String, messageId: String)

  public static func choose(board: BoardSpec, group: String, picks: [String]) -> BoardOp {
    let anchor = BoardAnchor(page: board.page, x: board.rect.x, y: board.rect.y, group: group, choice: picks)
    return .create(anchor: anchor, text: picks.isEmpty ? "Clear \(group)" : picks.joined(separator: ", "))
  }

  public static func submit(page: String, round: String, submit: Bool) -> BoardOp {
    .create(anchor: BoardAnchor(page: page, x: 0, y: 0, round: round, submit: submit), text: "\(submit ? "Submit" : "Withdraw") \(round)")
  }

  public static func verdict(_ verdict: BoardAnchor.Verdict, group: String, canvas: CanvasSpec, page: String, text: String) -> BoardOp? {
    let members = (canvas.groups[group]?.boards ?? []).compactMap { canvas.boards[$0] }
    guard !members.isEmpty else { return nil }
    let x = members.map { $0.rect.x + $0.rect.w }.max()!
    let y = members.map(\.rect.y).min()!
    return .create(anchor: BoardAnchor(page: page, x: x, y: y, group: group, verdict: verdict), text: verdict == .pass ? "Pass" : text)
  }

  public static func box(page: String, board: String, box: BoardMarkBox, text: String) -> BoardOp {
    let mark: JSONValue = ["kind": "box", "x": .number(box.x), "y": .number(box.y), "w": .number(box.w), "h": .number(box.h), "board": .string(board)]
    let anchor = BoardAnchor(page: page, x: jsRound(box.x + box.w), y: jsRound(box.y), board: board, extra: ["marks": [mark]])
    return .create(anchor: anchor, text: text)
  }

  public static func pin(page: String, board: String, x: Double, y: Double, text: String) -> BoardOp {
    .create(anchor: BoardAnchor(page: page, x: jsRound(x), y: jsRound(y), board: board), text: text)
  }

  public var hubOp: JSONValue {
    switch self {
    case .create(let anchor, let text): ["op": "create", "anchor": anchor.json, "text": .string(text)]
    case .reply(let threadId, let text): ["op": "reply", "threadId": .string(threadId), "text": .string(text)]
    case .delete(let threadId, let messageId): ["op": "delete", "threadId": .string(threadId), "messageId": .string(messageId)]
    }
  }

  public var relayRequest: JSONValue { ["op": "comment", "comment": hubOp] }

  var cloudBody: JSONValue? {
    switch self {
    case .create, .reply: hubOp
    case .delete: nil
    }
  }
}
