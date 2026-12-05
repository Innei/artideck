import Foundation

public struct GroupChoice: Equatable, Sendable {
  public var choice: String?
  public var choices: [String]
  public var byRecommendation: Bool
  public var at: String?
  public var by: CommentMessage.Author?
}

public struct RoundSubmission: Equatable, Sendable {
  public var submitted: Bool
  public var at: String?
  public var by: CommentMessage.Author?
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

  private static func latest(_ threads: [BoardThread], where match: (BoardThread) -> Bool) -> (thread: BoardThread, at: String, by: CommentMessage.Author)? {
    var found: (thread: BoardThread, at: String, by: CommentMessage.Author)?
    for thread in threads {
      guard let message = thread.firstLive, match(thread) else { continue }
      if found == nil || message.at >= found!.at { found = (thread, message.at, message.author == .agent ? .agent : .human) }
    }
    return found
  }

  public static func groupChoice(_ threads: [BoardThread], group: String, recommend: [String]) -> GroupChoice {
    let found = latest(threads) { $0.anchor.group == group && $0.anchor.choice != nil }
    let picks = found?.thread.anchor.choice ?? []
    if let first = picks.first { return GroupChoice(choice: first, choices: picks, byRecommendation: false, at: found!.at, by: found!.by) }
    if let first = recommend.first {
      return GroupChoice(choice: first, choices: recommend, byRecommendation: true, at: found?.at, by: found?.by)
    }
    return GroupChoice(choice: nil, choices: [], byRecommendation: false, at: found?.at, by: found?.by)
  }

  public static func roundSubmission(_ threads: [BoardThread], round: String) -> RoundSubmission {
    guard let found = latest(threads, where: { $0.anchor.round == round && $0.anchor.submit != nil }) else { return RoundSubmission(submitted: false) }
    return RoundSubmission(submitted: found.thread.anchor.submit == true, at: found.at, by: found.by)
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
      submittedAt: submission.submitted ? submission.at : nil
    )
  }
}
