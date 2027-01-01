@testable import ArtideckKit
import Foundation
import Testing

@MainActor
struct VerifySenderTests {
  private final class Calls {
    var hub: [JSONValue] = []
    var cloud: [VerifyOp] = []
  }

  private func pendingReport() throws -> VerifyPayload {
    var payload = try VerifyPayload(json: JSONDecoder().decode(JSONValue.self, from: fixture("verify-payload.json")))
    payload.threads = []
    return payload
  }

  private func judge(_ reach: VerifyReach, calls: Calls, status: Double = 200, threads: [JSONValue] = []) -> VerifySender {
    VerifySender(
      artifact: "cloud1",
      judged: VerifyJudged(threads: [], stale: []),
      reach: reach,
      hub: { request in
        calls.hub.append(request)
        return ["status": .number(status), "body": ["comments": ["version": 1, "threads": .array(threads)], "stale": []]]
      },
      cloud: { op in calls.cloud.append(op) },
      now: { "2027-01-01T00:00:00.000Z" }
    )
  }

  @Test func theHubCarriesEveryOpWhileItIsThere() async {
    let calls = Calls()
    let judge = judge(VerifyReach(hub: true, cloud: true), calls: calls)
    #expect(await judge.send(.pass(claim: "c", hashes: ["claim:c": "h1"])))
    #expect(await judge.send(.waive(gap: "g", text: "")))
    #expect(await judge.send(.undo(threadId: "t")))
    #expect(calls.cloud.isEmpty)
    #expect(calls.hub.map { $0["op"] } == ["api", "api", "api"])
    #expect(calls.hub.map { $0["path"] } == Array(repeating: "/api/verify/cloud1/comments", count: 3))
    #expect(calls.hub.map { $0["body"]?["op"] } == ["verdict", "waive", "undo"])
    #expect(calls.hub[0]["body"]?["hash"] == "h1")
  }

  @Test func withoutTheHubOnlyVerdictsGoToCloud() async {
    let calls = Calls()
    let reach = VerifyReach(hub: false, cloud: true)
    let judge = judge(reach, calls: calls)
    #expect(reach.offers(.verdict))
    #expect(!reach.offers(.waive))
    #expect(!reach.offers(.undo))
    #expect(await judge.send(.reject(claim: "c", text: "no", hashes: [:])))
    #expect(!(await judge.send(.waive(gap: "g", text: ""))))
    #expect(!(await judge.send(.undo(threadId: "t"))))
    #expect(calls.hub.isEmpty)
    #expect(calls.cloud == [.verdict(claim: "c", verdict: .reject, text: "no", hash: nil)])
  }

  @Test func nothingIsOfferedWhenNeitherChannelIsThere() {
    let reach = VerifyReach(hub: false, cloud: false)
    #expect([VerifyOp.Kind.verdict, .waive, .undo].filter(reach.offers).isEmpty)
  }

  @Test func aRefusedOpLeavesTheThreadsAsTheyWere() async {
    let calls = Calls()
    let judge = judge(VerifyReach(hub: true, cloud: false), calls: calls, status: 400)
    #expect(!(await judge.send(.pass(claim: "c", hashes: [:]))))
    #expect(judge.judged.threads.isEmpty)
  }

  @Test func aPassPostedToCloudLeavesTheNeedsAtOnceAndARejectStaysAhead() async throws {
    var payload = try pendingReport()
    let before = VerifyReceipt(payload)
    #expect(before.needs.map(\.id) == ["real-hosts", "claude-monitor", "windows", "ruling-pi", "ruling-reminder", "ruling-subscribe", "rulings"])
    let judge = judge(VerifyReach(hub: false, cloud: true), calls: Calls())
    #expect(await judge.send(.pass(claim: "ruling-pi", hashes: payload.hashes)))
    #expect(await judge.send(.reject(claim: "rulings", text: "no", hashes: payload.hashes)))
    payload.threads = judge.judged.threads
    let after = VerifyReceipt(payload)
    #expect(after.needs.map(\.id) == ["real-hosts", "claude-monitor", "windows", "rulings", "ruling-reminder", "ruling-subscribe"])
    #expect(after.handled.map(\.id) == ["ruling-pi"])
    #expect(judge.judged.undoable(claim: "ruling-pi") == nil)
  }

  @Test func theHubsThreadsReplaceTheShownOnesAndItsPassCanBeUndone() async {
    let pass: JSONValue = [
      "id": "t1", "anchor": ["claim": "c", "verdict": "pass", "hash": "h"], "status": "resolved", "statusAt": "2027-01-01T00:00:00.000Z",
      "messages": [["id": "m1", "author": "human", "text": "Pass", "at": "2027-01-01T00:00:00.000Z"]],
    ]
    let judge = judge(VerifyReach(hub: true, cloud: false), calls: Calls(), threads: [pass])
    #expect(await judge.send(.pass(claim: "c", hashes: [:])))
    #expect(judge.judged.threads.map(\.id) == ["t1"])
    #expect(judge.judged.undoable(claim: "c") == "t1")
    #expect(judge.received(["type": "report-comments", "comments": ["threads": []], "stale": []]))
    #expect(judge.judged.threads.isEmpty)
  }
}
