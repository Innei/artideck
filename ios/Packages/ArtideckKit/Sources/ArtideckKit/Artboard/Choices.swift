import Foundation

public struct GroupChoice: Equatable, Sendable {
  public var choice: String?
  public var choices: [String]
  public var byRecommendation: Bool
  public var at: String?
  public var by: CommentMessage.Author?
}

public struct RoundReceipt: Equatable, Sendable {
  public var at: String
  public var name: String?

  public init(at: String, name: String? = nil) {
    self.at = at
    self.name = name
  }
}

public struct RoundCorrection: Equatable, Sendable {
  public var id: String
  public var at: String
}

public struct RoundSubmission: Equatable, Sendable {
  public var submitted: Bool
  public var at: String?
  public var by: CommentMessage.Author?
  public var received: RoundReceipt?
  public var corrects: RoundCorrection?
}

public enum RoundState: Equatable, Sendable { case open, submitted, closed }

public struct RoundSummary: Equatable, Sendable {
  public var round: RoundInfo
  public var state: RoundState
  public var total: Int
  public var chosen: Int
  public var byRecommendation: [String]
  public var unanswered: [String]
  public var comments: Int
  public var submittedAt: String?
  public var receipt: RoundReceipt?
  /// While a received submit is being corrected: the groups changed since it.
  public var changed: [String]?

  public var allChosen: Bool { total > 0 && chosen == total }
}

public enum Choices {
  public static func value(_ picks: [String]) -> JSONValue {
    switch picks.count {
    case 0: .null
    case 1: .string(picks[0])
    default: .array(picks.map(JSONValue.string))
    }
  }

  private static func within(_ picks: [String], _ combine: [[String]]) -> Bool {
    picks.count <= 1 || combine.contains { set in picks.allSatisfy(set.contains) }
  }

  public static func nextPicks(_ picks: [String], board: String, combine: [[String]]) -> [String] {
    if picks.contains(board) { return picks.filter { $0 != board } }
    let added = picks + [board]
    return within(added, combine) ? added : [board]
  }

  private static func latest(_ threads: [BoardThread], until: String? = nil, where match: (BoardThread) -> Bool) -> (thread: BoardThread, at: String, by: CommentMessage.Author)? {
    var found: (thread: BoardThread, at: String, by: CommentMessage.Author)?
    for thread in threads {
      guard let message = thread.firstLive, match(thread) else { continue }
      if let until, message.at > until { continue }
      if found == nil || message.at >= found!.at { found = (thread, message.at, message.author == .agent ? .agent : .human) }
    }
    return found
  }

  /// The group's choice as it stood at `until` when given.
  public static func groupChoice(_ threads: [BoardThread], group: String, recommend: [String], until: String? = nil) -> GroupChoice {
    let found = latest(threads, until: until) { $0.anchor.group == group && $0.anchor.choice != nil }
    let picks = found?.thread.anchor.choice ?? []
    if let first = picks.first { return GroupChoice(choice: first, choices: picks, byRecommendation: false, at: found!.at, by: found!.by) }
    if let first = recommend.first {
      return GroupChoice(choice: first, choices: recommend, byRecommendation: true, at: found?.at, by: found?.by)
    }
    return GroupChoice(choice: nil, choices: [], byRecommendation: false, at: found?.at, by: found?.by)
  }

  /// The round's latest submit or withdraw record (a group sent on its own is not one). A submit the
  /// agent replied to is received; a later record after a received submit corrects it.
  public static func roundSubmission(_ threads: [BoardThread], round: String) -> RoundSubmission {
    let records = threads.compactMap { thread -> (thread: BoardThread, at: String, by: CommentMessage.Author)? in
      guard let message = thread.firstLive, thread.anchor.round == round, thread.anchor.submit != nil, thread.anchor.group == nil else { return nil }
      return (thread, message.at, message.author == .agent ? .agent : .human)
    }
    .enumerated()
    .sorted { $0.element.at != $1.element.at ? $0.element.at < $1.element.at : $0.offset < $1.offset }
    .map(\.element)
    guard let found = records.last else { return RoundSubmission(submitted: false) }
    let submitted = found.thread.anchor.submit == true
    let base = records.dropLast().reversed().first { $0.thread.anchor.submit == true && receipt(of: $0.thread, by: $0.by) != nil }
    return RoundSubmission(
      submitted: submitted,
      at: found.at,
      by: found.by,
      received: submitted ? receipt(of: found.thread, by: found.by) : nil,
      corrects: base.map { RoundCorrection(id: $0.thread.id, at: $0.at) }
    )
  }

  private static func receipt(of thread: BoardThread, by: CommentMessage.Author) -> RoundReceipt? {
    guard let first = thread.firstLive else { return nil }
    let reply = by == .agent ? first : thread.messages.first { !$0.deleted && $0.author == .agent && $0.at >= first.at }
    return reply.map { RoundReceipt(at: $0.at, name: $0.name) }
  }

  /// The groups whose choice differs from how it stood at `since`.
  public static func changedGroups(_ threads: [BoardThread], groups: [(id: String, recommend: [String])], since: String) -> [String] {
    groups.filter { group in
      let before = groupChoice(threads, group: group.id, recommend: group.recommend, until: since)
      let now = groupChoice(threads, group: group.id, recommend: group.recommend)
      return before.byRecommendation != now.byRecommendation || Set(before.choices) != Set(now.choices) || before.choices.count != now.choices.count
    }.map(\.id)
  }

  public static func state(of round: RoundInfo, threads: [BoardThread]) -> RoundState {
    round.closed ? .closed : roundSubmission(threads, round: round.id).submitted ? .submitted : .open
  }

  public static func current(_ rounds: [RoundInfo], page: String, canvas: CanvasSpec, threads: [BoardThread]) -> RoundSummary? {
    guard let round = rounds.filter({ $0.page == page && !$0.closed }).last else { return nil }
    let state = state(of: round, threads: threads)
    guard state != .closed else { return nil }
    let boards = Set(round.groups.flatMap { canvas.groups[$0]?.boards ?? [] })
    let groups = Set(round.groups)
    let comments = threads.filter { thread in
      guard !thread.anchor.isChoiceRecord, thread.hasLiveMessage else { return false }
      return thread.anchor.board.map(boards.contains) == true || thread.anchor.group.map(groups.contains) == true
    }.count
    let picked = round.groups.map { ($0, groupChoice(threads, group: $0, recommend: canvas.groups[$0]?.recommend ?? [])) }
    let submission = roundSubmission(threads, round: round.id)
    return RoundSummary(
      round: round,
      state: state,
      total: round.groups.count,
      chosen: picked.filter { $0.1.choice != nil && !$0.1.byRecommendation }.count,
      byRecommendation: picked.filter { $0.1.byRecommendation }.map(\.0),
      unanswered: picked.filter { $0.1.choice == nil }.map(\.0),
      comments: comments,
      submittedAt: submission.submitted ? submission.at : nil,
      receipt: submission.received,
      changed: changed(round, canvas: canvas, threads: threads, submission: submission)
    )
  }

  static func changed(_ round: RoundInfo, canvas: CanvasSpec, threads: [BoardThread], submission: RoundSubmission) -> [String]? {
    guard let corrects = submission.corrects else { return nil }
    return changedGroups(threads, groups: round.groups.map { ($0, canvas.groups[$0]?.recommend ?? []) }, since: corrects.at)
  }
}
