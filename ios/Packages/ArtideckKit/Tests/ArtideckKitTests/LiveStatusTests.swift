import ArtideckKit
import Testing

struct LiveStatusTests {
  private let online = RelayPresence(online: true, machine: "Studio")

  @Test(arguments: [RelayPresence.Rejection.subscription, .paused, .full])
  func aRefusedViewerSaysWhyInsteadOfOffline(reason: RelayPresence.Rejection) {
    let refused = RelayPresence(online: false, rejected: reason, reason: "x")
    #expect(LiveStatus.of(presence: refused, format: .allowed, bound: false, syncing: false) == .refused(reason))
  }

  @Test func aComputerThatWentAwayIsOffline() {
    #expect(LiveStatus.of(presence: .offline, format: .allowed, bound: true, syncing: true) == .offline)
    #expect(LiveStatus.of(presence: nil, format: .allowed, bound: false, syncing: false) == .connecting)
  }

  @Test func anOnlineComputerEditsOnceBoundAndSynced() {
    #expect(LiveStatus.of(presence: online, format: .allowed, bound: true, syncing: true) == .editing(machine: "Studio"))
    #expect(LiveStatus.of(presence: online, format: .allowed, bound: false, syncing: false) == .connecting)
    #expect(LiveStatus.of(presence: online, format: .updateApp, bound: false, syncing: false) == .readOnly(.updateApp))
  }
}
