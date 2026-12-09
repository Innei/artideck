@testable import ArtideckKit
import Foundation
import Testing

struct AskMenuTests {
  private let single = DocumentAsk(id: "owner", blockId: "b1", recommend: "cloud", options: [
    AskOption(value: "both", label: "Both", hint: "needs conflict replay"),
    AskOption(value: "cloud", label: "Cloud only", hint: "no double writes"),
  ])
  private let combined = DocumentAsk(id: "notify", blockId: "b1", recommend: "email slack", combine: [["email", "slack", "sms"]], max: 2, options: [
    AskOption(value: "email", label: "Email"),
    AskOption(value: "slack", label: "Slack"),
    AskOption(value: "sms", label: "SMS"),
    AskOption(value: "none", label: "None"),
  ])
  private let open = DocumentAsk(id: "why", blockId: "b1", placeholder: "Tell me", options: [])

  private func thread(_ anchor: [String: JSONValue], author: CommentMessage.Author = .human, second: Int = 1) -> CommentThread {
    var full: [String: JSONValue] = ["blockId": "b1", "quote": ""]
    full.merge(anchor) { _, new in new }
    let at = String(format: "2026-12-09T00:00:%02d.000Z", second)
    return CommentThread(id: "t\(second)", anchor: .object(full), status: "open", statusAt: at, messages: [CommentMessage(id: "m\(second)", author: author, text: "x", at: at)])
  }

  private func menu(_ ask: DocumentAsk, _ threads: [CommentThread] = [], canAct: Bool = true, failed: Bool = false) -> AskMenuModel? {
    guard case .menu(let model) = AskPresentation.make(Asks.views([ask], threads: threads)[0], canAct: canAct, failed: failed) else { return nil }
    return model
  }

  @Test func aSingleChoiceListsTheRecommendationFirstAndChecksWhatCounts() throws {
    let model = try #require(menu(single))
    #expect(model.rows.map(\.value) == ["cloud", "both"])
    #expect(model.rows[0].recommended && model.rows[0].checked && model.rows[0].hint == "no double writes")
    #expect(!model.rows[1].checked && model.rows.allSatisfy { $0.enabled && !$0.checkbox })
    #expect(!model.keepsOpen && model.write == true && model.restore == nil && !model.locked)
  }

  @Test func aChangedAnswerOffersToRestoreTheRecommendation() throws {
    let model = try #require(menu(single, [thread(["ask": "owner", "choice": "both", "answer": .null])]))
    #expect(model.rows.first { $0.value == "both" }?.checked == true)
    #expect(model.restore == .recommendation)
    var plain = single
    plain.recommend = nil
    let plainModel = try #require(menu(plain, [thread(["ask": "owner", "choice": "both", "answer": .null])]))
    #expect(plainModel.restore == .clear)
  }

  @Test func aCombinedQuestionStaysOpenAndGreysOutAdditionsOnceFull() throws {
    let model = try #require(menu(combined))
    #expect(model.keepsOpen)
    let rows = Dictionary(uniqueKeysWithValues: model.rows.map { ($0.value, $0) })
    #expect(rows["email"]!.checked && rows["slack"]!.checked && rows["email"]!.checkbox)
    #expect(!rows["sms"]!.enabled)
    #expect(rows["none"]!.enabled && !rows["none"]!.checkbox)
  }

  @Test func writingAfterTogglingKeepsTheToggledPicksAndTheCloseSendsNothing() {
    let view = Asks.views([combined], threads: [])[0]
    var session = AskMenuSession()
    #expect(session.pick("slack", checkbox: true, keepsOpen: true, in: view) == nil)
    #expect(session.writeChoices(view) == ["email"])
    #expect(session.ended(view) == nil)
  }

  @Test func writingAfterTheCloseAlreadySentKeepsWhatItSent() {
    let view = Asks.views([combined], threads: [])[0]
    var session = AskMenuSession()
    _ = session.pick("slack", checkbox: true, keepsOpen: true, in: view)
    #expect(session.ended(view) == AskSend(choices: ["email"], text: nil))
    #expect(session.writeChoices(view) == ["email"])
  }

  @Test func restoringOrRetryingDropsWhatWasToggled() {
    let view = Asks.views([combined], threads: [])[0]
    var session = AskMenuSession()
    _ = session.pick("slack", checkbox: true, keepsOpen: true, in: view)
    session.discard(view.id)
    #expect(session.ended(view) == nil)
    #expect(session.picks(view.id) == nil)
  }

  @Test func aRowThatClosesTheMenuSendsAtOnceAndForgetsTheToggles() {
    let view = Asks.views([combined], threads: [])[0]
    var session = AskMenuSession()
    _ = session.pick("slack", checkbox: true, keepsOpen: true, in: view)
    #expect(session.pick("none", checkbox: false, keepsOpen: true, in: view) == AskSend(choices: ["none"], text: nil))
    #expect(session.ended(view) == nil)
  }

  @Test func anOpeningMenuForgetsThePreviousClose() {
    let view = Asks.views([combined], threads: [])[0]
    var session = AskMenuSession()
    _ = session.pick("slack", checkbox: true, keepsOpen: true, in: view)
    _ = session.ended(view)
    session.opened(view.id)
    #expect(session.writeChoices(view) == [])
  }

  @Test func aMenuRebuiltFromPendingPicksShowsThemAndFreesTheCap() throws {
    let view = Asks.views([combined], threads: [])[0]
    guard case .menu(let model) = AskPresentation.make(view, canAct: true, failed: false, picks: ["email"]) else { Issue.record("no menu"); return }
    let rows = Dictionary(uniqueKeysWithValues: model.rows.map { ($0.value, $0) })
    #expect(rows["email"]!.checked && !rows["slack"]!.checked && rows["sms"]!.enabled)
  }

  @Test func picksInAMenuToggleFromWhatIsShown() {
    let view = Asks.views([combined], threads: [])[0]
    #expect(AskPresentation.picks(after: "slack", in: view, current: nil) == ["email"])
    #expect(AskPresentation.picks(after: "sms", in: view, current: ["email"]) == ["email", "sms"])
    #expect(AskPresentation.picks(after: "none", in: view, current: ["email"]) == ["none"])
  }

  @Test func anOpenQuestionGoesStraightToWriting() {
    let view = Asks.views([open], threads: [thread(["ask": "why", "choice": .null, "answer": "Because"])])[0]
    #expect(AskPresentation.make(view, canAct: true, failed: false) == .write(prefill: "Because"))
  }

  @Test func aFailedSendPutsRetryFirstEvenForAnOpenQuestion() throws {
    let model = try #require(menu(open, [thread(["ask": "why", "choice": .null, "answer": "Because"])], failed: true))
    #expect(model.retry && model.write == true)
  }

  @Test func aLockedQuestionShowsItsAnswerAndOffersAComment() throws {
    let submit = thread(["blockId": "*", "submit": true, "asks": ["owner"]], second: 2)
    let note = thread(["ask": "owner", "note": true], author: .agent, second: 3)
    let model = try #require(menu(single, [submit, note]))
    #expect(model.locked && model.comment && model.write == false && model.restore == nil)
    #expect(model.rows.allSatisfy { !$0.enabled })
    #expect(model.note == "x")
  }

  @Test func withoutTheRightToActThereIsNoMenu() {
    #expect(AskPresentation.make(Asks.views([single], threads: [])[0], canAct: false, failed: false) == nil)
  }
}
