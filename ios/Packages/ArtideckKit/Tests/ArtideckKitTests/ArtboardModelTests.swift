@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardModelTests {
  private let payload: ArtboardPayload

  init() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    var payload = try #require(ArtboardPayload(json: raw))
    payload.canvas.notes["r3-title"] = nil
    self.payload = payload
  }

  private func model() -> ArtboardModel {
    ArtboardModel(payload: payload, page: "r2", threads: [], stale: [], otherTitle: "其他")
  }

  @Test func walksARoundFromFirstPickToSubmission() throws {
    var model = model()
    #expect(model.rounds.map(\.id) == ["r2-title"])
    #expect(model.pages(around: "layout-a").map(\.board) == ["layout-a", "layout-b", "layout-c", "card-a", "card-b", "card-c", "design", "loose"])

    let first = model.bar(at: "layout-a")
    #expect(first.questionIndex == 1 && first.questionTotal == 4)
    #expect(first.title == "赞助区布局")
    #expect(first.progress == RoundProgress(chosen: 0, total: 2))
    #expect(first.action == .choose)
    #expect(!first.recommended)
    #expect(model.bar(at: "layout-b").recommended)

    let pick = try #require(model.choose("layout-a"))
    #expect(pick.advance == "card-a")
    model.apply(pick.op, at: "2026-12-05T10:00:00.000Z")
    #expect(model.bar(at: "layout-a").action == .chosen)
    #expect(model.bar(at: "layout-a").progress == RoundProgress(chosen: 1, total: 2))

    let cardA = try #require(model.choose("card-a"))
    model.apply(cardA.op, at: "2026-12-05T10:01:00.000Z")
    let cardC = try #require(model.choose("card-c"))
    #expect(cardC.op.hubOp["anchor"]?["choice"] == ["card-a", "card-c"])
    #expect(cardC.advance == "design")
    model.apply(cardC.op, at: "2026-12-05T10:02:00.000Z")

    #expect(model.bar(at: "card-c").action == .submit(round: "r2-title"))
    #expect(model.bar(at: "card-c").chosen)
    #expect(model.bar(at: "layout-a").chosen)
    #expect(model.bar(at: "layout-b").action == .choose)
    #expect(!model.bar(at: "layout-b").chosen)
    #expect(model.bar(at: "card-c").progress == RoundProgress(chosen: 2, total: 2))

    let submit = try #require(model.submit(at: "card-c"))
    #expect(submit.hubOp["anchor"]?["round"] == "r2-title")
    model.apply(submit, at: "2026-12-05T10:03:00.000Z")
    #expect(model.bar(at: "card-c").action == .submitted(round: "r2-title"))
    #expect(model.bar(at: "layout-b").action == .submitted(round: "r2-title"))
    #expect(model.bar(at: "card-c").chosen)
    #expect(!model.bar(at: "layout-b").chosen)
    #expect(model.choose("layout-b") == nil)
  }

  @Test func listsTheQuestionsARoundStillNeeds() throws {
    var model = model()
    let round = try #require(model.choiceRounds.first { $0.id == "r2-title" })
    #expect(model.unanswered(in: round) == ["layout", "cards"])
    let pick = try #require(model.choose("layout-b"))
    model.apply(pick.op, at: "2026-12-05T10:00:00.000Z")
    #expect(model.unanswered(in: round) == ["cards"])
  }

  @Test func unpickingAChoiceDoesNotAdvance() throws {
    var model = model()
    let pick = try #require(model.choose("layout-a"))
    model.apply(pick.op, at: "2026-12-05T10:00:00.000Z")
    let unpick = try #require(model.choose("layout-a"))
    #expect(unpick.advance == nil)
    #expect(unpick.op.hubOp["anchor"]?["choice"] == .null)
    model.apply(unpick.op, at: "2026-12-05T10:01:00.000Z")
    #expect(model.bar(at: "layout-a").action == .choose)
  }

  @Test func aVerifyGroupIsJudgedNotChosen() throws {
    var model = model()
    #expect(model.bar(at: "actual").action == .verdict(.pending))
    #expect(model.choose("actual") == nil)
    let reject = try #require(model.verdict(.reject, at: "actual", text: "颜色不对"))
    model.apply(reject, at: "2026-12-05T10:00:00.000Z")
    #expect(model.bar(at: "design").action == .verdict(.reject))
    let pass = try #require(model.verdict(.pass, at: "design", text: ""))
    model.apply(pass, at: "2026-12-05T10:01:00.000Z")
    #expect(model.bar(at: "clip").action == .verdict(.pass))
  }

  @Test func aLooseBoardHasNothingToDecide() {
    #expect(model().bar(at: "loose").action == .none)
  }

  @Test func aClosedRoundCannotBeChanged() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    let full = try #require(ArtboardPayload(json: raw))
    let model = ArtboardModel(payload: full, page: "r2", threads: [], stale: [], otherTitle: "其他")
    #expect(model.bar(at: "layout-a").action == .closed)
    #expect(model.choose("layout-a") == nil)
  }

  @Test func reloadedThreadsReplaceTheOptimisticOnes() throws {
    var model = model()
    let pick = try #require(model.choose("layout-a"))
    model.apply(pick.op, at: "2026-12-05T10:00:00.000Z")
    model.replace(threads: [], stale: [])
    #expect(model.bar(at: "layout-a").action == .choose)
  }

  @Test func aSubmittedRoundCanBeWithdrawn() throws {
    var model = model()
    for board in ["layout-a", "card-a"] {
      model.apply(try #require(model.choose(board)).op, at: "2026-12-05T10:00:00.000Z")
    }
    model.apply(try #require(model.submit(at: "card-a")), at: "2026-12-05T10:01:00.000Z")
    #expect(model.withdraw(at: "layout-a") != nil)
    let withdraw = try #require(model.withdraw(at: "card-a"))
    #expect(withdraw.hubOp["anchor"]?["round"] == "r2-title")
    #expect(withdraw.hubOp["anchor"]?["submit"] == false)
    model.apply(withdraw, at: "2026-12-05T10:02:00.000Z")
    #expect(model.bar(at: "card-a").action == .submit(round: "r2-title"))
    #expect(model.withdraw(at: "card-a") == nil)
  }

  private func comments(_ threads: [BoardThread]) -> [CommentThread] {
    threads.map { CommentThread(id: $0.id, anchor: $0.anchor.json, status: $0.status, statusAt: $0.statusAt, messages: $0.messages) }
  }

  @Test func aSubmitTheAgentReceivedIsChangedNotWithdrawn() throws {
    var model = model()
    for board in ["layout-a", "card-a"] {
      model.apply(try #require(model.choose(board)).op, at: "2026-12-05T10:00:00.000Z")
    }
    model.apply(try #require(model.submit(at: "card-a")), at: "2026-12-05T10:01:00.000Z")
    #expect(model.bar(at: "card-a").action == .submitted(round: "r2-title"))
    #expect(model.bar(at: "card-a").receipt == nil)

    var threads = model.threads
    let index = try #require(threads.lastIndex { $0.anchor.round == "r2-title" && $0.anchor.submit == true })
    let submitId = threads[index].id
    threads[index].messages.append(CommentMessage(id: "received", author: .agent, name: "Claude Code", text: "Received", at: "2026-12-05T10:02:00.000Z"))
    model.replace(threads: comments(threads), stale: [])
    #expect(model.bar(at: "card-a").action == .correct(round: "r2-title"))
    #expect(model.bar(at: "layout-b").action == .correct(round: "r2-title"))
    #expect(model.bar(at: "card-a").receipt == RoundReceipt(at: "2026-12-05T10:02:00.000Z", name: "Claude Code"))
    #expect(model.bar(at: "card-a").changed == nil)

    let reopen = try #require(model.withdraw(at: "card-a"))
    #expect(reopen.hubOp["anchor"]?["submit"] == false)
    #expect(reopen.hubOp["anchor"]?["group"] == nil)
    model.apply(reopen, at: "2026-12-05T10:03:00.000Z")
    #expect(Choices.roundSubmission(model.threads, round: "r2-title").corrects?.id == submitId)
    #expect(model.bar(at: "card-a").action == .submit(round: "r2-title"))
    #expect(model.bar(at: "card-a").receipt == nil)
    #expect(model.bar(at: "card-a").changed == [])

    model.apply(try #require(model.choose("layout-b")).op, at: "2026-12-05T10:04:00.000Z")
    #expect(model.bar(at: "layout-b").changed == ["layout"])
    model.apply(try #require(model.submit(at: "layout-b")), at: "2026-12-05T10:05:00.000Z")
    let resubmit = Choices.roundSubmission(model.threads, round: "r2-title")
    #expect(resubmit.submitted && resubmit.received == nil && resubmit.corrects?.id == submitId)
    #expect(model.bar(at: "layout-b").action == .submitted(round: "r2-title"))
  }

  @Test func aGroupSentOnItsOwnDoesNotSubmitTheRound() throws {
    var model = model()
    model.apply(.create(anchor: BoardAnchor(page: "r2", x: 0, y: 0, group: "layout", round: "r2-title", submit: true), text: "Send layout"), at: "2026-12-05T10:00:00.000Z")
    #expect(!Choices.roundSubmission(model.threads, round: "r2-title").submitted)
  }

  @Test func aPassCanBeTakenBack() throws {
    var model = model()
    #expect(model.undoPass(at: "design") == nil)
    model.apply(try #require(model.verdict(.pass, at: "design", text: "")), at: "2026-12-05T10:00:00.000Z")
    #expect(model.bar(at: "design").action == .verdict(.pass))
    let undo = try #require(model.undoPass(at: "design"))
    guard case .delete(let thread, let message) = undo else { Issue.record("undo is a delete"); return }
    let pass = try #require(model.threads.last)
    #expect(thread == pass.id && message == pass.messages.first?.id)
    model.apply(undo, at: "2026-12-05T10:01:00.000Z")
    #expect(model.bar(at: "design").action == .verdict(.pending))
    #expect(model.undoPass(at: "design") == nil)
  }

  @Test func aVerifyGroupNamesWhereAndWhenItsEvidenceWasCaptured() throws {
    let model = model()
    let provenance = try #require(model.bar(at: "design").provenance)
    #expect(provenance.from == "iPhone 17 Pro 模拟器")
    #expect(provenance.capturedAt == ISO8601DateFormatter().date(from: "2026-12-05T09:00:00Z"))
    #expect(model.bar(at: "layout-a").provenance == nil)
  }

  @Test func aVerifyGroupIsOnePageWithItsBoardsStackedInOrder() throws {
    let model = model()
    let pages = model.pages(around: "actual")
    let verify = try #require(pages.first { $0.question == "verify-cold" })
    #expect(verify.boards == ["design", "actual", "clip"])
    #expect(verify.board == "design")
    #expect(verify.option == 1 && verify.options == 1)
    #expect(pages.filter { $0.question == "verify-cold" }.count == 1)
    #expect(pages.first { $0.board == "layout-b" }?.boards == ["layout-b"])
    #expect(pages.firstIndex { $0.boards.contains("clip") } == pages.firstIndex(of: verify))
  }

  @Test func anExpandedVerifyGroupGivesEachBoardItsOwnPageAgain() {
    let model = model()
    let pages = model.pages(around: "actual", expanded: ["verify-cold"])
    #expect(pages.filter { $0.question == "verify-cold" }.map(\.board) == ["design", "actual", "clip"])
    #expect(pages.filter { $0.question == "verify-cold" }.map(\.boards) == [["design"], ["actual"], ["clip"]])
    #expect(pages.first { $0.board == "actual" }?.options == 3)
  }

  @Test func evidenceInAVerifyGroupIsNotLetteredLikeOptions() throws {
    let model = model()
    let design = try #require(model.pages(around: "design").first { $0.board == "design" })
    let layout = try #require(model.pages(around: "layout-a").first { $0.board == "layout-a" })
    #expect(model.header(of: design, title: "设计稿") == "设计稿")
    #expect(model.header(of: layout, title: "左右分栏") == "A · 左右分栏")
  }
}
