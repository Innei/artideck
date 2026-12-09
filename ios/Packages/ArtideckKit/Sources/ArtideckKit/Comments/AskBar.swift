import Foundation

public enum AskBarState: Equatable, Sendable {
  case draft(answered: Int, total: Int)
  case approval(id: String)
  case submitted(canWithdraw: Bool)

  public static func make(views: [AskView], canAct: Bool, canWithdraw: Bool) -> AskBarState? {
    guard canAct else { return nil }
    let views = views.filter { $0.state != .orphan }
    if let approval = Asks.pendingApproval(views) { return .approval(id: approval.id) }
    let drafts = views.filter { $0.state == .draft }
    if !drafts.isEmpty {
      return .draft(answered: drafts.filter { $0.choice != nil || $0.text != nil }.count, total: drafts.count)
    }
    return views.contains { $0.state == .submitted } ? .submitted(canWithdraw: canWithdraw) : nil
  }
}
