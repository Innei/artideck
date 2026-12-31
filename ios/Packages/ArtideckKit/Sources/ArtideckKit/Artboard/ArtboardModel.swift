import Foundation

public struct RoundProgress: Equatable, Sendable {
  public var chosen: Int
  public var total: Int

  public init(chosen: Int, total: Int) {
    self.chosen = chosen
    self.total = total
  }
}

public struct PagerBar: Equatable, Sendable {
  public enum Action: Equatable, Sendable {
    case choose, chosen, submit(round: String), submitted(round: String), correct(round: String), closed, verdict(GroupVerdict.State), none
  }

  public var questionIndex: Int
  public var questionTotal: Int
  public var title: String
  public var option: Int
  public var options: Int
  public var progress: RoundProgress?
  public var action: Action
  public var recommended: Bool
  public var round: String?
  public var chosen = false
  public var provenance: Provenance?
  /// The agent's receipt of the round's standing submit.
  public var receipt: RoundReceipt?
  /// While a received submit is being corrected: the groups changed since it.
  public var changed: [String]?
}

public struct Provenance: Equatable, Sendable {
  public var from: String?
  public var capturedAt: Date?

  init?(from: String?, capturedAt: String?) {
    let at = capturedAt.flatMap(Self.date)
    guard from?.isEmpty == false || at != nil else { return nil }
    self.from = from?.isEmpty == false ? from : nil
    self.capturedAt = at
  }

  private static func date(_ text: String) -> Date? {
    let precise = ISO8601DateFormatter()
    precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return precise.date(from: text) ?? ISO8601DateFormatter().date(from: text)
  }
}

public struct ArtboardModel: Sendable {
  public let payload: ArtboardPayload
  public let page: String
  public let rounds: [PhoneRound]
  public let choiceRounds: [RoundInfo]
  public private(set) var threads: [BoardThread]
  public private(set) var stale: Set<String>

  public init(payload: ArtboardPayload, page: String, threads: [CommentThread], stale: Set<String>, otherTitle: String) {
    self.payload = payload
    self.page = page
    rounds = ArtboardRounds.phoneRounds(payload.canvas, payload.layout, page: page, otherTitle: otherTitle)
    choiceRounds = ArtboardRounds.choiceRounds(payload.canvas, payload.layout)
    self.threads = BoardThread.all(threads)
    self.stale = stale
  }

  public var canvas: CanvasSpec { payload.canvas }

  public mutating func replace(threads: [CommentThread], stale: Set<String>) {
    self.threads = BoardThread.all(threads)
    self.stale = stale
  }

  public mutating func apply(_ op: BoardOp, at time: String) {
    if case .delete(let thread, let message) = op {
      remove(message, from: thread)
      return
    }
    guard case .create(let anchor, let text) = op else { return }
    let id = "local-\(threads.count)-\(time)"
    threads.append(BoardThread(id: id, anchor: anchor, status: anchor.verdict == .reject ? "open" : "resolved", statusAt: time, messages: [
      CommentMessage(id: "\(id)-m", author: .human, text: text, at: time),
    ]))
  }

  private mutating func remove(_ message: String, from thread: String) {
    guard let index = threads.firstIndex(where: { $0.id == thread }) else { return }
    threads[index].messages = threads[index].messages.map { old in
      old.id == message ? CommentMessage(id: old.id, author: old.author, name: old.name, avatar: old.avatar, text: old.text, at: old.at, deleted: true) : old
    }
  }

  public func round(containing board: String) -> PhoneRound? {
    rounds.first { $0.questions.contains { $0.boards.contains(board) } }
  }

  /// The pages of the round holding `board`. A verify group is one page with its boards stacked,
  /// unless it is in `expanded`, where each board has a page again.
  public func pages(around board: String, expanded: Set<String> = []) -> [PagerPage] {
    guard let round = round(containing: board) else { return [] }
    let stacked = Set(round.questions.map(\.id).filter { canvas.groups[$0]?.verify == true && !expanded.contains($0) })
    return ArtboardRounds.pagerPages(round, stacked: stacked)
  }

  public func question(of board: String) -> Question? {
    round(containing: board)?.questions.first { $0.boards.contains(board) }
  }

  public func startBoard(focus: String?) -> String? {
    ArtboardRounds.startBoard(rounds, focus: focus)
  }

  public func header(of page: PagerPage, title: String) -> String {
    canvas.groups[page.question]?.verify == true ? title : page.header(title: title)
  }

  public func bar(at board: String) -> PagerBar {
    let page = ArtboardRounds.pageOf(rounds, board: board)
    let question = question(of: board)
    var bar = PagerBar(
      questionIndex: page?.questionIndex ?? 1,
      questionTotal: page?.questionTotal ?? 1,
      title: page?.questionTitle ?? canvas.boards[board]?.title ?? board,
      option: page?.option ?? 1,
      options: page?.options ?? 1,
      progress: nil,
      action: .none,
      recommended: false,
      round: page?.round
    )
    guard let question, let group = canvas.groups[question.id] else { return bar }
    if group.verify {
      bar.action = .verdict(Verdicts.groupVerdict(threads, group: question.id, stale: stale).state)
      bar.provenance = Provenance(from: group.from, capturedAt: group.capturedAt)
      return bar
    }
    guard group.choose else { return bar }
    bar.recommended = group.recommend.contains(board)
    guard let info = ArtboardRounds.roundOfGroup(choiceRounds, group: question.id) else { return bar }
    bar.progress = progress(of: info)
    let found = Choices.groupChoice(threads, group: question.id, recommend: group.recommend)
    let chosen = !found.byRecommendation && found.choices.contains(board)
    bar.chosen = chosen
    let submission = Choices.roundSubmission(threads, round: info.id)
    switch Choices.state(of: info, threads: threads) {
    case .closed: bar.action = .closed
    case .submitted:
      bar.receipt = submission.received
      bar.action = submission.received == nil ? .submitted(round: info.id) : .correct(round: info.id)
    case .open:
      bar.changed = Choices.changed(info, canvas: canvas, threads: threads, submission: submission)
      if chosen, let progress = bar.progress, progress.chosen == progress.total {
        bar.action = .submit(round: info.id)
      } else {
        bar.action = chosen ? .chosen : .choose
      }
    }
    return bar
  }

  public func progress(of round: RoundInfo) -> RoundProgress {
    RoundProgress(chosen: round.groups.count - unanswered(in: round).count, total: round.groups.count)
  }

  public func unanswered(in round: RoundInfo) -> [String] {
    round.groups.filter { group in
      let found = Choices.groupChoice(threads, group: group, recommend: canvas.groups[group]?.recommend ?? [])
      return found.choice == nil || found.byRecommendation
    }
  }

  public func choose(_ board: String) -> (op: BoardOp, advance: String?)? {
    guard let question = question(of: board), let group = canvas.groups[question.id], group.choose, !group.verify,
      let spec = canvas.boards[board], let info = ArtboardRounds.roundOfGroup(choiceRounds, group: question.id),
      Choices.state(of: info, threads: threads) == .open
    else { return nil }
    let found = Choices.groupChoice(threads, group: question.id, recommend: group.recommend)
    let picks = found.byRecommendation ? [] : found.choices
    let next = Choices.nextPicks(picks, board: board, combine: group.combine)
    let advance = next.contains(board) ? round(containing: board).flatMap { ArtboardRounds.questionStep($0, from: board, by: 1) } : nil
    return (BoardOp.choose(board: spec, group: question.id, picks: next), advance)
  }

  public func submit(at board: String) -> BoardOp? {
    guard case .submit(let round) = bar(at: board).action, let info = choiceRounds.first(where: { $0.id == round }) else { return nil }
    return .submit(page: info.page, round: info.id, submit: true)
  }

  public func verdict(_ verdict: BoardAnchor.Verdict, at board: String, text: String) -> BoardOp? {
    guard let question = question(of: board), canvas.groups[question.id]?.verify == true else { return nil }
    return BoardOp.verdict(verdict, group: question.id, canvas: canvas, page: page, text: text)
  }

  /// Withdraws the round's submit, or reopens it for a correction once the agent received it: the
  /// same record, which the hub reads as a correction of the received submit.
  public func withdraw(at board: String) -> BoardOp? {
    let round: String
    switch bar(at: board).action {
    case .submitted(let id), .correct(let id): round = id
    default: return nil
    }
    guard let info = choiceRounds.first(where: { $0.id == round }) else { return nil }
    return .submit(page: info.page, round: info.id, submit: false)
  }

  public func undoPass(at board: String) -> BoardOp? {
    guard let question = question(of: board), canvas.groups[question.id]?.verify == true else { return nil }
    let pass = threads.last { $0.anchor.group == question.id && $0.anchor.verdict == .pass && $0.hasLiveMessage }
    guard let pass, let message = pass.messages.first(where: { !$0.deleted }) else { return nil }
    return .delete(threadId: pass.id, messageId: message.id)
  }
}
