@testable import ArtideckKit
import Foundation
import Testing

struct VerifyReportTests {
  private func published() throws -> VerifyPayload {
    try VerifyPayload(json: JSONDecoder().decode(JSONValue.self, from: fixture("verify-payload.json")))
  }

  @Test func decodesAPublishedReport() throws {
    let payload = try published()
    let report = try #require(payload.report)
    #expect(report.title == "评论改为 hub 推送：验证")
    #expect(report.items.count == 12)
    guard case .claim(let first) = report.items[0] else { Issue.record("first item is not a claim"); return }
    #expect(first.id == "end-to-end")
    #expect(first.judge == .agent)
    #expect(first.evidence.map(\.kind) == ["rich", "output"])
    #expect(first.evidence[1] == .output(src: "evidence/end-to-end.txt", missing: false))
    #expect(payload.lines["evidence/end-to-end.txt"] == 61)
    #expect(payload.threads.count == 4)
    let evidence = payload.richStates(for: "end-to-end")
    #expect(evidence.count == 1)
    #expect(evidence[0]["root"]?["children"]?.array?.contains { $0["type"]?.string == "table" } == true)
    guard case .gap(let gap) = report.items[9] else { Issue.record("tenth item is not a gap"); return }
    #expect(gap.id == "real-hosts")
    #expect(!gap.needs.isEmpty)
  }

  @Test func sortsARealReportTheWayTheWebDoes() throws {
    let receipt = try VerifyReceipt(published())
    #expect(receipt.needs.map(\.id) == ["real-hosts", "claude-monitor", "windows"])
    #expect(receipt.handled.map(\.id) == ["ruling-pi", "ruling-reminder", "ruling-subscribe", "rulings"])
    #expect(receipt.checked.map { $0.claims.map(\.claim.id) } == [["end-to-end"], ["two-hubs"], ["restarts"], ["cloud-suite", "hooks-suite"]])
    #expect(receipt.tally == VerifyTally(needYou: 0, rejected: 0, checked: 5, notVerified: 3, orphaned: 0, done: false))
  }

  @Test func keepsItemsOfAKindItDoesNotKnow() throws {
    let json = #"{"title":"t","report":{"title":"t","items":[{"kind":"poll","id":"p"}]},"rich":{},"comments":{"threads":[]}}"#
    let payload = try VerifyPayload(json: JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)))
    #expect(payload.report?.items == [.other("poll")])
  }
}

struct ClaimStateTests {
  private let agentClaim = VerifyClaim(id: "c", title: "t", judge: .agent, from: "darwin", evidence: [.output(src: "o.txt", missing: false)])
  private let humanClaim = VerifyClaim(id: "c", title: "t", judge: .human, evidence: [.rich(xml: "<p>x</p>")])

  private func thread(_ id: String, _ verdict: VerifyVerdict?, status: String = "open", at: String, author: String = "user", deleted: Bool = false, waive: Bool = false, gap: String? = nil) -> VerifyThread {
    VerifyThread(
      id: id,
      anchor: VerifyAnchor(claim: gap == nil ? "c" : nil, gap: gap, verdict: verdict, waive: waive),
      status: status,
      statusAt: at,
      messages: [VerifyMessage(id: id + "m", author: author, text: "x", at: at, deleted: deleted)]
    )
  }

  @Test func anAgentClaimWithOutputAndProvenanceIsChecked() {
    #expect(ClaimState(agentClaim, threads: [], stale: []).status == .checked)
    #expect(ClaimState(humanClaim, threads: [], stale: []).status == .pending)
  }

  @Test func anAgentClaimWithoutOutputWaits() {
    let claim = VerifyClaim(id: "c", title: "t", judge: .agent, from: "darwin", evidence: [.output(src: "o.txt", missing: true)])
    #expect(ClaimState(claim, threads: [], stale: []).status == .pending)
  }

  @Test func theLatestLiveVerdictDecides() {
    let reject = thread("a", .reject, at: "2026-01-01T00:00:00Z")
    let pass = thread("b", .pass, status: "resolved", at: "2026-01-02T00:00:00Z")
    #expect(ClaimState(humanClaim, threads: [reject], stale: []).status == .reject)
    #expect(ClaimState(humanClaim, threads: [reject], stale: []).rejectThreads == 1)
    #expect(ClaimState(humanClaim, threads: [pass, reject], stale: []).status == .pass)
    let resolvedReject = thread("a", .reject, status: "resolved", at: "2026-01-01T00:00:00Z")
    #expect(ClaimState(humanClaim, threads: [resolvedReject], stale: []).status == .pending)
  }

  @Test func deletedVerdictsDoNotCount() {
    let gone = thread("a", .pass, at: "2026-01-01T00:00:00Z", deleted: true)
    #expect(ClaimState(humanClaim, threads: [gone], stale: []).status == .pending)
  }

  @Test func aVerdictOnOlderEvidenceAsksAgain() {
    let pass = thread("a", .pass, at: "2026-01-01T00:00:00Z")
    let state = ClaimState(humanClaim, threads: [pass], stale: ["a"])
    #expect(state.status == .pending)
    #expect(state.evidenceUpdated)
  }

  @Test func aGapIsWaivedByItsLatestLiveWaive() {
    let gap = VerifyGap(id: "g", title: "t", why: "w", needs: "n")
    let waive = thread("w", nil, at: "2026-01-01T00:00:00Z", waive: true, gap: "g")
    #expect(VerifyGap.waived(gap, threads: [waive], stale: []))
    #expect(!VerifyGap.waived(gap, threads: [waive], stale: ["w"]))
    #expect(!VerifyGap.waived(gap, threads: [], stale: []))
    let withdrawn = thread("w", nil, at: "2026-01-01T00:00:00Z", deleted: true, waive: true, gap: "g")
    #expect(!VerifyGap.waived(gap, threads: [withdrawn], stale: []))
  }
}
