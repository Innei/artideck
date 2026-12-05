import Foundation

public struct BoardAnchor: Equatable, Sendable {
  public var page: String
  public var x: Double
  public var y: Double
  public var board: String?
  public var group: String?
  public var verdict: Verdict?
  public var choice: [String]?
  public var round: String?
  public var submit: Bool?
  public var extra: [String: JSONValue]

  public enum Verdict: String, Sendable { case pass, reject }

  public init(page: String, x: Double, y: Double, board: String? = nil, group: String? = nil, verdict: Verdict? = nil, choice: [String]? = nil, round: String? = nil, submit: Bool? = nil, extra: [String: JSONValue] = [:]) {
    self.page = page
    self.x = x
    self.y = y
    self.board = board
    self.group = group
    self.verdict = verdict
    self.choice = choice
    self.round = round
    self.submit = submit
    self.extra = extra
  }

  static let nameLimit = 100
  static let pickLimit = 32
  static let known: Set<String> = ["page", "x", "y", "board", "group", "verdict", "choice", "round", "submit"]

  private static func name(_ value: JSONValue?) -> String? {
    guard let text = value?.string, !text.isEmpty, text.count <= nameLimit else { return nil }
    return text
  }

  public static func read(_ json: JSONValue) -> BoardAnchor? {
    guard case .object(let object) = json, let page = name(json["page"]),
      let x = json["x"]?.number, x.isFinite, let y = json["y"]?.number, y.isFinite
    else { return nil }
    var anchor = BoardAnchor(page: page, x: x, y: y)
    if let board = object["board"] {
      guard let value = name(board) else { return nil }
      anchor.board = value
    }
    if let group = object["group"] {
      guard let value = name(group) else { return nil }
      anchor.group = value
    }
    if let verdict = object["verdict"] {
      guard anchor.group != nil, let value = verdict.string.flatMap(Verdict.init(rawValue:)) else { return nil }
      anchor.verdict = value
    }
    if let choice = object["choice"] {
      guard anchor.group != nil, let picks = readChoice(choice) else { return nil }
      anchor.choice = picks
    }
    if let round = object["round"] {
      guard let value = name(round) else { return nil }
      anchor.round = value
    }
    if let submit = object["submit"] {
      guard anchor.round != nil, let value = submit.bool else { return nil }
      anchor.submit = value
    }
    anchor.extra = object.filter { !known.contains($0.key) }
    return anchor
  }

  private static func readChoice(_ value: JSONValue) -> [String]? {
    switch value {
    case .null: return []
    case .string: return name(value).map { [$0] }
    case .array(let items):
      guard (2...pickLimit).contains(items.count) else { return nil }
      let picks = items.compactMap { name($0) }
      guard picks.count == items.count, Set(picks).count == picks.count else { return nil }
      return picks
    default: return nil
    }
  }

  public var json: JSONValue {
    var object = extra
    object["page"] = .string(page)
    object["x"] = .number(x)
    object["y"] = .number(y)
    if let board { object["board"] = .string(board) }
    if let group { object["group"] = .string(group) }
    if let verdict { object["verdict"] = .string(verdict.rawValue) }
    if let choice { object["choice"] = Choices.value(choice) }
    if let round { object["round"] = .string(round) }
    if let submit { object["submit"] = .bool(submit) }
    return .object(object)
  }

  public var isChoiceRecord: Bool { choice != nil || submit != nil }
  public var marks: JSONValue? { extra["marks"] }
}

public struct BoardThread: Equatable, Sendable {
  public var id: String
  public var anchor: BoardAnchor
  public var status: String
  public var statusAt: String
  public var messages: [CommentMessage]

  init(id: String, anchor: BoardAnchor, status: String, statusAt: String, messages: [CommentMessage]) {
    self.id = id
    self.anchor = anchor
    self.status = status
    self.statusAt = statusAt
    self.messages = messages
  }

  public init?(_ thread: CommentThread) {
    guard let anchor = BoardAnchor.read(thread.anchor) else { return nil }
    id = thread.id
    self.anchor = anchor
    status = thread.status
    statusAt = thread.statusAt
    messages = thread.messages
  }

  public static func all(_ threads: [CommentThread]) -> [BoardThread] {
    threads.compactMap(BoardThread.init)
  }

  public var isOpen: Bool { status == "open" }
  public var firstLive: CommentMessage? { messages.first { !$0.deleted } }
  public var hasLiveMessage: Bool { firstLive != nil }
  public var openedAt: String { messages.first?.at ?? statusAt }
  public var isCommentThread: Bool { anchor.verdict != .pass && !anchor.isChoiceRecord }

  public static func pinNumbers(_ threads: [BoardThread]) -> [String: Int] {
    let ordered = threads.filter(\.isCommentThread).enumerated().sorted {
      $0.element.openedAt != $1.element.openedAt ? $0.element.openedAt < $1.element.openedAt : $0.offset < $1.offset
    }
    return Dictionary(uniqueKeysWithValues: ordered.enumerated().map { ($0.element.element.id, $0.offset + 1) })
  }
}
