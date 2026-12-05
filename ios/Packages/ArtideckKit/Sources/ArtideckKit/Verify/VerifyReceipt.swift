import Foundation

public enum ClaimStatus: String, Sendable {
  case checked, pending, pass, reject
}

public struct ClaimState: Equatable, Sendable {
  public let status: ClaimStatus
  public let at: String?
  public let byAgent: Bool
  public let evidenceUpdated: Bool
  public let rejectThreads: Int

  public init(_ claim: VerifyClaim, threads: [VerifyThread], stale: Set<String>) {
    let own = Self.oldestFirst(threads.filter { $0.anchor.claim == claim.id && $0.anchor.verdict != nil && $0.alive })
    rejectThreads = own.filter { $0.anchor.verdict == .reject && $0.status == "open" }.count
    guard let latest = own.last else {
      let settled = claim.judge == .agent
        && !(claim.from ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && Self.hasOutput(claim)
        && claim.unmatched.isEmpty
      status = settled ? .checked : .pending
      at = nil
      byAgent = false
      evidenceUpdated = false
      return
    }
    at = latest.openedAt
    byAgent = latest.messages.first?.author == "agent"
    evidenceUpdated = stale.contains(latest.id)
    if evidenceUpdated {
      status = .pending
    } else if latest.anchor.verdict == .pass {
      status = .pass
    } else {
      status = latest.status == "open" ? .reject : .pending
    }
  }

  static func oldestFirst(_ threads: [VerifyThread]) -> [VerifyThread] {
    threads.enumerated()
      .sorted { $0.element.openedAt == $1.element.openedAt ? $0.offset < $1.offset : $0.element.openedAt < $1.element.openedAt }
      .map(\.element)
  }

  private static func hasOutput(_ claim: VerifyClaim) -> Bool {
    claim.evidence.contains { evidence in
      switch evidence {
      case .output(_, let missing): !missing
      case .rich(let xml): xml.range(of: #"<codeblock[\s>]"#, options: [.regularExpression, .caseInsensitive]) != nil
      }
    }
  }
}

extension VerifyGap {
  public static func waived(_ gap: VerifyGap, threads: [VerifyThread], stale: Set<String>) -> Bool {
    let latest = ClaimState.oldestFirst(threads.filter { $0.anchor.gap == gap.id && $0.anchor.waive && $0.alive }).last
    return latest.map { !stale.contains($0.id) } ?? false
  }
}

public struct VerifyTally: Equatable, Sendable {
  public let needYou: Int
  public let rejected: Int
  public let checked: Int
  public let notVerified: Int
  public let orphaned: Int
  public let done: Bool
}

public struct VerifyBoard: Equatable, Sendable {
  public let artboard: String
  public var total = 0
  public var pass = 0
  public var pending = 0
  public var reject = 0
  public var missing = 0
}

public struct VerifyReceipt: Sendable {
  public enum Entry: Sendable {
    case claim(VerifyClaim, ClaimState)
    case gap(VerifyGap)

    public var id: String {
      switch self {
      case .claim(let claim, _): claim.id
      case .gap(let gap): gap.id
      }
    }
  }

  public struct CheckedClaim: Sendable {
    public let claim: VerifyClaim
    public let state: ClaimState
  }

  public struct Group: Sendable {
    public let from: String
    public var claims: [CheckedClaim]
  }

  public let needs: [Entry]
  public let handled: [Entry]
  public let checked: [Group]
  public let boards: [VerifyBoard]
  public let reports: [VerifyReportRow]
  public let orphans: [VerifyThread]
  public let tally: VerifyTally

  public init(_ payload: VerifyPayload) {
    let items = payload.report?.items ?? []
    let threads = payload.threads
    let claimIDs = Set(items.compactMap { if case .claim(let claim) = $0 { claim.id } else { nil } })
    let rowStates = Dictionary(payload.rows.map { ("\($0.artboard)/\($0.group)", $0.state) }, uniquingKeysWith: { first, _ in first })
    orphans = threads.filter {
      $0.anchor.verdict == .reject && $0.status == "open" && $0.alive && !claimIDs.contains($0.anchor.claim ?? "")
    }
    var waiting: [CheckedClaim] = []
    var checkedClaims: [CheckedClaim] = []
    var gaps: [(VerifyGap, Bool)] = []
    var boards: [VerifyBoard] = []
    var reports: [VerifyReportRow] = []
    var stateNames: [String] = []
    for item in items {
      switch item {
      case .gap(let gap):
        gaps.append((gap, VerifyGap.waived(gap, threads: threads, stale: payload.stale)))
      case .row(let row):
        let state = rowStates[row.key] ?? "missing"
        stateNames.append(state)
        if let index = boards.firstIndex(where: { $0.artboard == row.artboard }) {
          boards[index].count(state)
        } else {
          var board = VerifyBoard(artboard: row.artboard)
          board.count(state)
          boards.append(board)
        }
      case .report(let report):
        stateNames.append("missing")
        reports.append(report)
      case .claim(let claim):
        let state = ClaimState(claim, threads: threads, stale: payload.stale)
        if state.status == .checked {
          checkedClaims.append(CheckedClaim(claim: claim, state: state))
        } else {
          stateNames.append(state.status.rawValue)
          waiting.append(CheckedClaim(claim: claim, state: state))
        }
      case .other:
        continue
      }
    }
    let unwaived = gaps.filter { !$0.1 }.map { Entry.gap($0.0) }
    let entries = { (status: ClaimStatus) in waiting.filter { $0.state.status == status }.map { Entry.claim($0.claim, $0.state) } }
    needs = unwaived + entries(.reject) + entries(.pending)
    handled = entries(.pass) + gaps.filter(\.1).map { Entry.gap($0.0) }
    var groups: [Group] = []
    for entry in checkedClaims {
      let from = entry.claim.from ?? ""
      if let index = groups.firstIndex(where: { $0.from == from }) {
        groups[index].claims.append(entry)
      } else {
        groups.append(Group(from: from, claims: [entry]))
      }
    }
    checked = groups
    self.boards = boards
    self.reports = reports
    let needYou = stateNames.filter { $0 == "pending" }.count
    let rejected = stateNames.filter { $0 == "reject" }.count
    tally = VerifyTally(
      needYou: needYou,
      rejected: rejected,
      checked: checkedClaims.count,
      notVerified: unwaived.count,
      orphaned: orphans.count,
      done: needYou == 0 && rejected == 0 && unwaived.isEmpty && orphans.isEmpty && !stateNames.contains("missing")
    )
  }
}

extension VerifyBoard {
  mutating func count(_ state: String) {
    total += 1
    switch state {
    case "pass": pass += 1
    case "pending": pending += 1
    case "reject": reject += 1
    default: missing += 1
    }
  }
}
