@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardChoicesTests {
  private let payload: ArtboardPayload
  private let expected: JSONValue
  private let threads: [BoardThread]
  private let beforePass: [BoardThread]

  init() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    payload = try #require(ArtboardPayload(json: raw))
    expected = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard-threads.json"))
    threads = try Self.decode(expected["threads"])
    beforePass = try Self.decode(expected["beforePass"])
  }

  private static func decode(_ value: JSONValue?) throws -> [BoardThread] {
    let data = try #require(value).data()
    let raw = try JSONDecoder().decode([CommentThread].self, from: data)
    let threads = BoardThread.all(raw)
    #expect(threads.count == raw.count)
    return threads
  }

  private static func strings(_ value: JSONValue?) -> [String] {
    if let one = value?.string { return [one] }
    return value?.array?.compactMap(\.string) ?? []
  }

  @Test func readsGroupChoicesLikeTheWeb() throws {
    for (group, spec) in payload.canvas.groups {
      for (key, recommend) in [("choices", spec.recommend), ("choicesWithoutRecommend", [])] {
        let want = try #require(expected[key]?[group])
        let mine = Choices.groupChoice(threads, group: group, recommend: recommend)
        #expect(mine.choice == want["choice"]?.string, "\(key) \(group)")
        #expect(mine.choices == Self.strings(want["choices"]), "\(key) \(group)")
        #expect(mine.byRecommendation == want["byRecommendation"]?.bool, "\(key) \(group)")
        #expect(mine.at == want["at"]?.string, "\(key) \(group)")
        #expect(mine.by?.rawValue == want["by"]?.string, "\(key) \(group)")
      }
    }
  }

  @Test func readsRoundSubmissionsLikeTheWeb() throws {
    for round in ["r1-title", "r2-title", "r3-title"] {
      let want = try #require(expected["submissions"]?[round])
      let mine = Choices.roundSubmission(threads, round: round)
      #expect(mine.submitted == want["submitted"]?.bool, "\(round)")
      #expect(mine.at == want["at"]?.string, "\(round)")
      #expect(mine.by?.rawValue == want["by"]?.string, "\(round)")
    }
  }

  @Test func readsVerdictsLikeTheWeb() throws {
    let pass = try #require(expected["passThread"]?.string)
    let cases: [(String, [BoardThread], Set<String>)] = [("rejected", beforePass, []), ("passed", threads, []), ("stale", threads, [pass]), ("none", [], []), ("resolvedReject", try Self.decode(expected["resolvedReject"]), [])]
    for (key, input, stale) in cases {
      let want = try #require(expected["verdicts"]?[key])
      let mine = Verdicts.groupVerdict(input, group: "verify-cold", stale: stale)
      let state: String = switch mine.state { case .pending: "pending"; case .pass: "pass"; case .reject: "reject" }
      #expect(state == want["state"]?.string, "\(key)")
      #expect(mine.at == want["at"]?.string, "\(key)")
      #expect(mine.byAgent == (want["by"]?.string == "agent"), "\(key)")
      #expect(mine.evidenceUpdated == want["evidenceUpdated"]?.bool, "\(key)")
      #expect(Double(mine.rejectThreads) == want["rejectThreads"]?.number, "\(key)")
    }
    for (key, input, page) in [("before", beforePass, "r2"), ("after", threads, "r2"), ("other", threads, "r1")] {
      let want = try #require(expected["progress"]?[key])
      let mine = Verdicts.progress(payload.canvas, payload.layout, page: page, threads: input, stale: [])
      #expect(Double(mine.passed) == want["passed"]?.number, "\(key)")
      #expect(Double(mine.total) == want["total"]?.number, "\(key)")
      #expect(mine.next == want["next"]?.string, "\(key)")
    }
  }

  @Test func togglesPicksLikeTheWeb() throws {
    for item in expected["picks"]?.array ?? [] {
      let combine = item["combine"]?.array?.map { Self.strings($0) } ?? []
      let mine = Choices.nextPicks(Self.strings(item["current"]), board: item["board"]?.string ?? "", combine: combine)
      #expect(mine == Self.strings(item["next"]))
    }
    for item in expected["choiceValue"]?.array ?? [] {
      #expect(Choices.value(Self.strings(item["picks"])) == item["value"])
    }
  }

  @Test func numbersCommentPinsLikeTheWeb() throws {
    #expect(threads.filter(\.isCommentThread).map(\.id) == Self.strings(expected["commentThreads"]))
    let pins = BoardThread.pinNumbers(threads)
    let want = try #require(expected["pins"]?.object)
    #expect(pins.count == want.count)
    for (id, number) in want { #expect(pins[id].map(Double.init) == number.number, "\(id)") }
  }

  @Test func validatesAnchorsLikeTheWeb() throws {
    for item in expected["anchors"]?.array ?? [] {
      let input = try #require(item["anchor"])
      let mine = BoardAnchor.read(input)
      if item["read"] == .null {
        #expect(mine == nil, "\(input)")
      } else {
        #expect(mine?.json == item["read"], "\(input)")
      }
    }
  }

  @Test func summarisesTheOpenRound() throws {
    let rounds = ArtboardRounds.choiceRounds(payload.canvas, payload.layout)
    let summary = try #require(Choices.current(rounds, page: "r1", canvas: payload.canvas, threads: threads))
    #expect(summary.round.id == "r1-title")
    #expect(summary.state == .open)
    #expect(summary.total == 1)
    #expect(summary.chosen == 1)
    #expect(summary.allChosen)
    #expect(summary.unanswered.isEmpty)
    #expect(Choices.current(rounds, page: "r2", canvas: payload.canvas, threads: threads) == nil)
    let empty = try #require(Choices.current(rounds, page: "r1", canvas: payload.canvas, threads: []))
    #expect(empty.chosen == 0)
    #expect(empty.byRecommendation == ["old"])
    #expect(!empty.allChosen)
  }
}
