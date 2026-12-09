@testable import ArtideckKit
import Foundation
import Testing

private let asks: [DocumentAsk] = [
  DocumentAsk(id: "pre-test", blockId: "b1", recommend: "report", options: [
    AskOption(value: "tests", label: "补测试"),
    AskOption(value: "report", label: "只说明"),
  ]),
  DocumentAsk(id: "more", blockId: "b2", options: []),
]

private let combined: [DocumentAsk] = [
  DocumentAsk(id: "notify", blockId: "b1", recommend: "email slack", combine: [["email", "slack"], ["slack", "sms"]], max: 2, options: [
    AskOption(value: "email", label: "邮件"),
    AskOption(value: "slack", label: "Slack"),
    AskOption(value: "sms", label: "短信", hint: "每条约 ¥0.05"),
    AskOption(value: "none", label: "都不要"),
  ]),
]

private final class Clock {
  var tick = 0
  func record(_ anchor: [String: JSONValue], author: CommentMessage.Author = .human, text: String = "x") -> CommentThread {
    tick += 1
    let at = String(format: "2026-11-03T00:00:%02d.000Z", tick)
    var full: [String: JSONValue] = ["blockId": "b1", "quote": ""]
    full.merge(anchor) { _, new in new }
    return CommentThread(id: "t\(tick)", anchor: .object(full), status: "open", statusAt: at, messages: [
      CommentMessage(id: "m\(tick)", author: author, text: text, at: at),
    ])
  }

  func submit(_ list: [DocumentAsk], _ threads: [CommentThread]) -> CommentThread {
    record(["blockId": "*", "submit": true, "asks": .array(Asks.draftIDs(list, threads: threads).map(JSONValue.string))])
  }

  func withdraw(_ threads: [CommentThread]) -> CommentThread {
    record(["blockId": "*", "submit": false, "of": .string(Asks.latestSubmission(threads)!.id)])
  }
}

private func view(_ threads: [CommentThread], _ id: String, _ list: [DocumentAsk] = asks) -> AskView {
  Asks.views(list, threads: threads).first { $0.id == id }!
}

struct AskViewsTests {
  @Test func anUntouchedQuestionIsADraftAnsweredByItsRecommendation() {
    let pre = view([], "pre-test")
    #expect(pre.state == .draft && pre.choice == "report" && pre.text == nil && pre.byRecommendation && !pre.changed)
    let more = view([], "more")
    #expect(more.state == .draft && more.choice == nil && more.text == nil)
  }

  @Test func theLatestAnswerWinsAndMarksTheQuestionChanged() {
    let c = Clock()
    let threads = [
      c.record(["ask": "pre-test", "choice": "report", "answer": .null]),
      c.record(["ask": "pre-test", "choice": .null, "answer": "小改动直接做"]),
    ]
    let v = view(threads, "pre-test")
    #expect(v.choice == nil && v.text == "小改动直接做" && !v.byRecommendation && v.changed)
  }

  @Test func aSubmitCoversTheDraftsANoteSettlesOneALaterSubmitTakesOnlyNewDrafts() {
    let c = Clock()
    #expect(Asks.draftIDs(asks, threads: []) == ["pre-test", "more"])
    var threads = [c.submit(asks, [])]
    #expect(view(threads, "more").state == .submitted)
    threads.append(c.record(["ask": "more", "note": true], author: .agent, text: "已记下"))
    let settled = view(threads, "more")
    #expect(settled.state == .settled && settled.note == "已记下")
    let grown = asks + [DocumentAsk(id: "new", blockId: "b3", options: [])]
    #expect(Asks.draftIDs(grown, threads: threads) == ["new"])
  }

  @Test func aWithdrawnSubmitReturnsItsQuestionsToDrafts() {
    let c = Clock()
    var threads = [c.submit(asks, [])]
    #expect(Asks.canWithdraw(threads))
    threads.append(c.withdraw(threads))
    #expect(view(threads, "pre-test").state == .draft)
    #expect(Asks.latestSubmission(threads)?.withdrawn == true)
    #expect(!Asks.canWithdraw(threads))
  }

  @Test func aWithdrawIsRefusedOnceACoveredQuestionHasANote() {
    let c = Clock()
    var threads = [c.submit(asks, [])]
    threads.append(c.record(["ask": "more", "note": true], author: .agent))
    #expect(!Asks.canWithdraw(threads))
  }

  @Test func nothingIsLeftToSubmitOnceEveryQuestionIsSubmitted() {
    let c = Clock()
    let threads = [c.submit(asks, [])]
    #expect(Asks.draftIDs(asks, threads: threads).isEmpty)
  }

  @Test func aQuestionRemovedFromTheDocumentIsAnOrphanThatKeepsItsAnswer() {
    let c = Clock()
    let v = view([c.record(["ask": "gone", "choice": .null, "answer": "kept"])], "gone")
    #expect(v.state == .orphan && v.text == "kept")
  }

  @Test func aChoiceWhoseOptionWasRenamedReadsAsUnanswered() {
    let c = Clock()
    var renamed = asks
    renamed[0].options = [AskOption(value: "report", label: "只说明")]
    let v = view([c.record(["ask": "pre-test", "choice": "tests", "answer": .null])], "pre-test", renamed)
    #expect(v.choice == "report" && v.byRecommendation && v.stale == ["tests"])
  }

  @Test func anAgentAnswerAfterTheNoteUpdatesASettledQuestion() {
    let c = Clock()
    var threads = [c.submit(asks, [])]
    threads.append(c.record(["ask": "pre-test", "note": true], author: .agent))
    threads.append(c.record(["ask": "pre-test", "choice": "tests", "answer": .null], author: .agent))
    let v = view(threads, "pre-test")
    #expect(v.state == .settled && v.choice == "tests")
  }

  @Test func deletedMessagesDoNotCount() {
    let c = Clock()
    let gone = c.record(["ask": "pre-test", "choice": "tests", "answer": .null])
    let deleted = CommentThread(id: gone.id, anchor: gone.anchor, status: gone.status, statusAt: gone.statusAt, messages: gone.messages.map {
      CommentMessage(id: $0.id, author: $0.author, text: $0.text, at: $0.at, deleted: true)
    })
    #expect(view([deleted], "pre-test").byRecommendation)
  }
}

struct CombinedAskTests {
  private func notify(_ threads: [CommentThread], _ list: [DocumentAsk] = combined) -> AskView { view(threads, "notify", list) }

  @Test func anUntouchedQuestionIsAnsweredByItsRecommendedCombination() {
    let v = notify([])
    #expect(v.choice == "email" && v.choices == ["email", "slack"] && v.recommended == ["email", "slack"] && v.byRecommendation && !v.changed)
  }

  @Test func picksEqualToTheRecommendationInAnotherOrderAreUnchanged() {
    let c = Clock()
    let v = notify([c.record(["ask": "notify", "choice": ["slack", "email"], "answer": .null])])
    #expect(v.choices == ["slack", "email"] && !v.byRecommendation && !v.changed)
  }

  @Test func picksAndANoteAreKeptTogetherAndCountAsChanged() {
    let c = Clock()
    let v = notify([c.record(["ask": "notify", "choice": ["slack", "sms"], "answer": "Slack 只发 #ops"])])
    #expect(v.choices == ["slack", "sms"] && v.text == "Slack 只发 #ops" && v.changed)
  }

  @Test func aNoteAloneAnswersTheQuestionWithoutPicks() {
    let c = Clock()
    let v = notify([c.record(["ask": "notify", "choice": .null, "answer": "先不发通知"])])
    #expect(v.choices.isEmpty && v.choice == nil && v.text == "先不发通知" && v.changed)
  }

  @Test func aRemovedOptionDropsOnlyThatPick() {
    let c = Clock()
    var fewer = combined
    fewer[0].recommend = "slack"
    fewer[0].options.removeAll { $0.value == "email" }
    fewer[0].combine = [["slack", "sms"]]
    let v = notify([c.record(["ask": "notify", "choice": ["email", "slack"], "answer": .null])], fewer)
    #expect(v.choices == ["slack"] && v.stale == ["email"] && !v.byRecommendation)
  }

  @Test func picksTheNewRulesNoLongerAllowAreDroppedWholeTheNoteStays() {
    let c = Clock()
    var single = combined
    single[0].recommend = "email"
    single[0].combine = nil
    single[0].max = nil
    let noted = notify([c.record(["ask": "notify", "choice": ["email", "slack"], "answer": "只在工作日"])], single)
    #expect(noted.choices.isEmpty && noted.stale == ["email", "slack"] && noted.text == "只在工作日" && noted.changed)
    let bare = notify([c.record(["ask": "notify", "choice": ["email", "slack"], "answer": .null])], single)
    #expect(bare.choices == ["email"] && bare.byRecommendation && bare.stale == ["email", "slack"])
  }

  @Test func remoteAnswersAgreeWhenTheirSetsMatchInAnyOrder() {
    let c = Clock()
    let threads = [
      c.record(["ask": "notify", "choice": ["email", "slack"], "answer": .null, "remote": true]),
      c.record(["ask": "notify", "choice": ["slack", "email"], "answer": .null, "remote": true]),
    ]
    let v = notify(threads)
    #expect(v.state == .submitted && v.choices == ["slack", "email"])
    #expect(v.others?.map(\.choices) == [["email", "slack"], ["slack", "email"]])
  }

  @Test func remoteAnswersThatDisagreeLeaveTheQuestionADraft() {
    let c = Clock()
    let threads = [
      c.record(["ask": "notify", "choice": "none", "answer": .null, "remote": true]),
      c.record(["ask": "notify", "choice": ["email", "slack"], "answer": .null, "remote": true]),
    ]
    #expect(notify(threads).state == .draft && notify(threads).byRecommendation)
  }

  @Test func picksToggleWithinOneSetAndReplaceAcrossSets() {
    let rules = combined[0].combine
    #expect(Asks.nextPicks(["email"], "slack", combine: rules) == ["email", "slack"])
    #expect(Asks.nextPicks(["email", "slack"], "slack", combine: rules) == ["email"])
    #expect(Asks.nextPicks(["email"], "sms", combine: rules) == ["sms"])
    #expect(Asks.nextPicks(["email"], "none", combine: rules) == ["none"])
    #expect(Asks.picksFit(combined[0], ["email", "slack"]))
    #expect(!Asks.picksFit(combined[0], ["email", "sms"]))
  }

  @Test func answerTextNamesTheLabelsOrTheWrittenAnswer() {
    let options = combined[0].options
    #expect(Asks.answerText(options, choices: ["email", "slack"], answer: nil) == "邮件 + Slack")
    #expect(Asks.answerText(options, choices: [], answer: "先不发") == "先不发")
    #expect(Asks.answerText(options, choices: [], answer: nil) == "—")
  }
}

struct AskDocumentTests {
  @Test func asksAreReadFromTheDocumentWithTheBlockThatHoldsThem() throws {
    let state = try JSONDecoder().decode(JSONValue.self, from: Data("""
      {"root":{"type":"root","children":[
        {"type":"paragraph","$":{"blockId":"p1"},"children":[
          {"type":"text","text":"Pick: "},
          {"type":"ask","askId":"notify","recommend":"email slack","combine":[["email","slack"]],"max":2,
           "options":[{"value":"email","label":"邮件"},{"value":"slack","label":"Slack","hint":"#ops"}]}
        ]},
        {"type":"list","$":{"blockId":"l1"},"children":[
          {"type":"listitem","children":[{"type":"ask","askId":"approve","options":[{"value":"approve","label":"批准"},{"value":"revise","label":"修改"}]}]}
        ]}
      ]}}
      """.utf8))
    let found = Asks.inDocument(state)
    #expect(found.map(\.id) == ["notify", "approve"])
    #expect(found[0].blockId == "p1" && found[0].combine == [["email", "slack"]] && found[0].max == 2 && found[0].options[1].hint == "#ops")
    #expect(found[1].blockId == "l1" && found[1].recommend == nil)
  }
}

struct AskRecordTests {
  @Test func answersSubmitsAndNotesAreNotComments() {
    let c = Clock()
    let comment = c.record([:])
    let answer = c.record(["ask": "more", "choice": .null, "answer": "x"])
    let submit = c.submit(asks, [])
    let page = CommentsPage(threads: [comment, answer, submit], signedIn: true, canComment: true, canRemove: true)
    #expect(page.comments.map(\.id) == [comment.id])
    #expect(answer.isAskRecord && submit.isAskRecord && !comment.isAskRecord)
  }
}

struct AskBarStateTests {
  private let approval = DocumentAsk(id: "approve", blockId: "b9", options: [
    AskOption(value: "approve", label: "批准"), AskOption(value: "revise", label: "修改"),
  ])

  @Test func untouchedQuestionsAlreadyNeedASubmit() {
    let views = Asks.views(asks, threads: [])
    #expect(AskBarState.make(views: views, canAct: true, canWithdraw: false) == .draft(answered: 1, total: 2, blank: ["more"]))
  }

  @Test func theApprovalButtonsShowOnlyWhenEverythingElseIsAnswered() {
    let c = Clock()
    let list = asks + [approval]
    #expect(AskBarState.make(views: Asks.views(list, threads: []), canAct: true, canWithdraw: false) == .draft(answered: 1, total: 3, blank: ["more", "approve"]))
    let answered = [c.record(["ask": "more", "choice": .null, "answer": "ok"])]
    #expect(AskBarState.make(views: Asks.views(list, threads: answered), canAct: true, canWithdraw: false) == .approval(id: "approve"))
    #expect(Asks.pendingApproval(Asks.views(list, threads: answered))?.id == "approve")
  }

  @Test func afterASubmitTheBarOffersAWithdrawUntilTheAgentAnswers() {
    let c = Clock()
    let threads = [c.submit(asks, [])]
    let views = Asks.views(asks, threads: threads)
    #expect(AskBarState.make(views: views, canAct: true, canWithdraw: Asks.canWithdraw(threads)) == .submitted(canWithdraw: true))
  }

  @Test func noBarWithoutTheRightToActOrWithoutQuestions() {
    #expect(AskBarState.make(views: Asks.views(asks, threads: []), canAct: false, canWithdraw: false) == nil)
    #expect(AskBarState.make(views: [], canAct: true, canWithdraw: false) == nil)
  }

  @Test func orphansStayOutOfTheBar() {
    let c = Clock()
    let views = Asks.views([], threads: [c.record(["ask": "gone", "choice": .null, "answer": "x"])])
    #expect(AskBarState.make(views: views, canAct: true, canWithdraw: false) == nil)
  }
}
