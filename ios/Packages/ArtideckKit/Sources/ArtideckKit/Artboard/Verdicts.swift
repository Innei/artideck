import Foundation

public struct GroupVerdict: Equatable, Sendable {
  public enum State: Equatable, Sendable { case pending, pass, reject }

  public var state: State
  public var at: String?
  public var byAgent: Bool
  public var evidenceUpdated: Bool
  public var rejectThreads: Int
}

public struct VerdictProgress: Equatable, Sendable {
  public var passed: Int
  public var total: Int
  public var next: String?
}

public enum Verdicts {
  public static func groupVerdict(_ threads: [BoardThread], group: String, stale: Set<String>) -> GroupVerdict {
    let own = threads
      .filter { $0.anchor.group == group && $0.anchor.verdict != nil && $0.hasLiveMessage }
      .enumerated()
      .sorted { $0.element.openedAt != $1.element.openedAt ? $0.element.openedAt < $1.element.openedAt : $0.offset < $1.offset }
      .map(\.element)
    let rejectThreads = own.filter { $0.anchor.verdict == .reject && $0.isOpen }.count
    guard let latest = own.last else { return GroupVerdict(state: .pending, byAgent: false, evidenceUpdated: false, rejectThreads: rejectThreads) }
    let at = latest.openedAt
    if stale.contains(latest.id) { return GroupVerdict(state: .pending, at: at, byAgent: false, evidenceUpdated: true, rejectThreads: rejectThreads) }
    let byAgent = latest.messages.first?.author == .agent
    if latest.anchor.verdict == .pass { return GroupVerdict(state: .pass, at: at, byAgent: byAgent, evidenceUpdated: false, rejectThreads: rejectThreads) }
    if !latest.isOpen { return GroupVerdict(state: .pending, at: at, byAgent: false, evidenceUpdated: false, rejectThreads: rejectThreads) }
    return GroupVerdict(state: .reject, at: at, byAgent: byAgent, evidenceUpdated: false, rejectThreads: rejectThreads)
  }

  public static func verifyGroups(_ canvas: CanvasSpec, _ layout: CanvasLayout, page: String) -> [String] {
    let rects = layout.pages[page]?.groups ?? [:]
    return canvas.groups
      .filter { $0.value.verify && $0.value.boards.contains { canvas.boards[$0]?.page == page } }
      .map(\.key)
      .sorted { a, b in
        let ra = rects[a], rb = rects[b]
        return (ra?.y ?? .infinity, ra?.x ?? .infinity, a) < (rb?.y ?? .infinity, rb?.x ?? .infinity, b)
      }
  }

  public static func progress(_ canvas: CanvasSpec, _ layout: CanvasLayout, page: String, threads: [BoardThread], stale: Set<String>) -> VerdictProgress {
    let states = verifyGroups(canvas, layout, page: page).map { ($0, groupVerdict(threads, group: $0, stale: stale).state) }
    return VerdictProgress(
      passed: states.filter { $0.1 == .pass }.count,
      total: states.count,
      next: states.first { $0.1 != .pass }?.0
    )
  }
}
