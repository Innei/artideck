@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardRoundsTests {
  private let payload: ArtboardPayload
  private let expected: JSONValue

  init() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    payload = try #require(ArtboardPayload(json: raw))
    expected = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard-rounds.json"))
  }

  private static func strings(_ value: JSONValue?) -> [String] { value?.array?.compactMap(\.string) ?? [] }
  private static func optional(_ value: JSONValue?) -> String? { value?.string }

  @Test func findsTheSameChoiceRoundsAsTheWeb() throws {
    let rounds = ArtboardRounds.choiceRounds(payload.canvas, payload.layout)
    let web = try #require(expected["choiceRounds"]?.array)
    #expect(rounds.count == web.count)
    for (round, want) in zip(rounds, web) {
      #expect(round.id == want["id"]?.string)
      #expect(round.page == want["page"]?.string)
      #expect(round.title == want["title"]?.string)
      #expect(round.groups == Self.strings(want["groups"]))
      #expect(round.closed == want["closed"]?.bool)
    }
  }

  @Test func ordersPhoneQuestionsTheWayTheWebDoes() throws {
    for page in payload.canvas.pages {
      let want = try #require(expected["pages"]?[page.id])
      let rounds = ArtboardRounds.phoneRounds(payload.canvas, payload.layout, page: page.id, otherTitle: "Other")
      let web = try #require(want["rounds"]?.array)
      #expect(rounds.map(\.id) == web.map { $0["id"]?.string }, "\(page.id)")
      #expect(rounds.map(\.title) == web.map { $0["title"]?.string ?? "" })
      for (round, wantRound) in zip(rounds, web) {
        let questions = wantRound["questions"]?.array ?? []
        #expect(round.questions.map(\.id) == questions.map { $0["id"]?.string ?? "" })
        #expect(round.questions.map(\.title) == questions.map { $0["title"]?.string ?? "" })
        #expect(round.questions.map(\.boards) == questions.map { Self.strings($0["boards"]) })
        #expect(round.questions.map(\.bounds) == questions.map { CanvasBounds(json: $0["bounds"]) })
      }

      let opening = try #require(want["opening"])
      let targets: [(String, String?)] = [("none", nil), ("layout", "layout"), ("round", "r3-title"), ("board", "card-b"), ("missing", "nope")]
      for (key, target) in targets {
        #expect(ArtboardRounds.openingQuestion(rounds, target: target)?.id == opening[key]?.string, "\(page.id) \(key)")
      }

      let list = ArtboardRounds.questionList(rounds)
      for step in want["steps"]?.array ?? [] {
        let id = step["id"]?.string ?? ""
        #expect(ArtboardRounds.stepQuestion(list, from: id, by: 1)?.id == step["next"]?.string)
        #expect(ArtboardRounds.stepQuestion(list, from: id, by: -1)?.id == step["previous"]?.string)
      }

      for (round, pages) in zip(rounds, want["pager"]?.array ?? []) {
        let mine = ArtboardRounds.pagerPages(round)
        let web = pages.array ?? []
        #expect(mine.count == web.count)
        for (page, wantPage) in zip(mine, web) {
          #expect(page.board == wantPage["board"]?.string)
          #expect(page.option == wantPage["option"]?.number.map(Int.init))
          #expect(page.options == wantPage["options"]?.number.map(Int.init))
          #expect(page.question == wantPage["question"]?.string)
          #expect(page.questionIndex == wantPage["questionIndex"]?.number.map(Int.init))
          #expect(page.questionTitle == wantPage["questionTitle"]?.string)
          #expect(page.questionTotal == wantPage["questionTotal"]?.number.map(Int.init))
          #expect(page.round == wantPage["round"]?.string)
        }
      }

      #expect(ArtboardRounds.startBoard(rounds, focus: nil) == want["start"]?["none"]?.string)
      #expect(ArtboardRounds.startBoard(rounds, focus: "cards") == want["start"]?["focus"]?.string)

      for step in want["questionSteps"]?.array ?? [] {
        let board = step["board"]?.string ?? ""
        let round = try #require(rounds.first { $0.questions.contains { $0.boards.contains(board) } })
        #expect(ArtboardRounds.questionStep(round, from: board, by: 1) == step["next"]?.string, "\(board)")
        #expect(ArtboardRounds.questionStep(round, from: board, by: -1) == step["previous"]?.string, "\(board)")
      }
    }
  }

  @Test func namesQuestionsWithoutARoundTitleWithTheFallback() throws {
    var canvas = payload.canvas
    canvas.notes = [:]
    let rounds = ArtboardRounds.phoneRounds(canvas, payload.layout, page: "r1", otherTitle: "其他")
    #expect(rounds.map(\.title) == ["其他"])
    #expect(rounds.first?.id == nil)
  }

  @Test func anOptionHeaderLettersOnlyTitlesThatAreNotLetteredYet() {
    func page(_ option: Int, of options: Int) -> PagerPage {
      PagerPage(board: "b", option: option, options: options, question: "q", questionIndex: 1, questionTitle: "", questionTotal: 1, round: nil)
    }
    #expect(page(3, of: 3).header(title: "C · 直接展开 Archie 面板") == "C · 直接展开 Archie 面板")
    #expect(page(2, of: 3).header(title: "一行 logo") == "B · 一行 logo")
    #expect(page(1, of: 2).header(title: "A 方案") == "A · A 方案")
    #expect(page(1, of: 1).header(title: "Only") == "Only")
  }
}
