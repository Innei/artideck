public enum LiveStatus: Equatable, Sendable {
  case connecting
  case offline
  case refused(RelayPresence.Rejection)
  case editing(machine: String?)
  case readOnly(DocumentFormat.Editing)

  public static func of(presence: RelayPresence?, format: DocumentFormat.Editing, bound: Bool, syncing: Bool) -> LiveStatus {
    guard let presence else { return .connecting }
    guard presence.online else { return presence.rejected.map(LiveStatus.refused) ?? .offline }
    if format != .allowed { return .readOnly(format) }
    return bound && syncing ? .editing(machine: presence.machine) : .connecting
  }
}
