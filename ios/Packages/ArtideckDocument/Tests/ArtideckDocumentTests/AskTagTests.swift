import ArtideckKit
@testable import ArtideckDocument
import Testing
import UIKit

@MainActor
struct AskTagTests {
  private let ask = DocumentAsk(id: "notify", blockId: "b1", recommend: "email", options: [
    AskOption(value: "email", label: "Email"),
    AskOption(value: "slack", label: "Slack"),
  ])
  private let open = DocumentAsk(id: "why", blockId: "b2", options: [])

  private func record(_ anchor: [String: JSONValue], author: CommentMessage.Author = .human, at: String = "2026-12-09T00:00:01.000Z") -> CommentThread {
    var full: [String: JSONValue] = ["blockId": "b1", "quote": ""]
    full.merge(anchor) { _, new in new }
    let thread: JSONValue = [
      "id": .string(UUID().uuidString), "anchor": .object(full), "status": "open", "statusAt": .string(at),
      "messages": [["id": .string(UUID().uuidString), "author": .string(author.rawValue), "text": "x", "at": .string(at)]],
    ]
    return try! JSONDecoder().decode(CommentThread.self, from: thread.data())
  }

  private func look(_ threads: [CommentThread], _ id: String = "notify", failed: Bool = false) -> AskTagLook {
    AskTagLook.make(Asks.views([ask, open], threads: threads).first { $0.id == id }!, failed: failed)
  }

  @Test func anUntouchedQuestionShowsItsRecommendation() {
    let tag = look([])
    #expect(tag.kind == .recommended && tag.answer == "Email" && tag.symbol == "questionmark.circle")
  }

  @Test func aQuestionWithNothingToShowIsPending() {
    let tag = look([], "why")
    #expect(tag.kind == .pending && tag.answer == nil && tag.symbol == "questionmark.circle")
  }

  @Test func aDraftShowsWhatWasPicked() {
    let tag = look([record(["ask": "notify", "choice": "slack", "answer": .null])])
    #expect(tag.kind == .draft && tag.answer == "Slack" && tag.symbol == "checkmark.circle.fill")
  }

  @Test func aWrittenAnswerShowsItsText() {
    let tag = look([record(["ask": "why", "choice": .null, "answer": "Because"])], "why")
    #expect(tag.kind == .draft && tag.answer == "Because")
  }

  @Test func aSubmittedQuestionIsSentAndASettledOneCarriesTheNote() {
    let submit = record(["blockId": "*", "submit": true, "asks": ["notify", "why"]])
    #expect(look([submit]).kind == .sent)
    let note = record(["ask": "notify", "note": true], author: .agent, at: "2026-12-09T00:00:02.000Z")
    let settled = look([submit, note])
    #expect(settled.kind == .settled && settled.answer == "Email")
  }

  @Test func aFailedSendWinsOverTheState() {
    let tag = look([record(["ask": "notify", "choice": "slack", "answer": .null])], failed: true)
    #expect(tag.kind == .failed && tag.answer == "Slack" && tag.symbol == "exclamationmark.circle.fill")
  }

  @Test func aFailedSendShowsTheAnswerThatDidNotGoThrough() {
    let tag = AskTagLook.make(Asks.views([ask], threads: [])[0], failed: true, attempted: "Slack")
    #expect(tag.kind == .failed && tag.answer == "Slack")
  }

  @Test func theTagResizesWhenItsStateChanges() throws {
    let node = KeptSnapshot(key: "1", type: "ask", version: 1, fields: ["askId": "notify", "recommend": "email", "options": [
      ["value": "email", "label": "Email"], ["value": "slack", "label": "Slack"],
    ]], block: false)
    let view = DocumentView()
    let state = try #require(BlockState.of(view.editor))
    let font = UIFont.systemFont(ofSize: 17)
    let before = KeptViews.size(node, width: 400, font: font, state: state)
    state.asks["notify"] = AskTagLook.make(Asks.views([ask], threads: [record(["ask": "notify", "choice": .null, "answer": "A much longer written answer"])])[0], failed: false)
    let after = KeptViews.size(node, width: 400, font: font, state: state)
    #expect(after.width > before.width)
  }
}
