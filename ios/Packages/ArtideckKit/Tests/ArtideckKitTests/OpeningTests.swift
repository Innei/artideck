import ArtideckKit
import Testing

struct OpeningTests {
  typealias Want = (stage: OpeningState.Stage, show: OpeningState.Show, localPort: Int?, editor: Bool)

  static let localLive = OpeningEvent.presence(OpeningPresence(embedPort: 27319, online: true, via: .direct))
  static let relayOnline = OpeningEvent.presence(OpeningPresence(online: true))
  static let relayOffline = OpeningEvent.presence(OpeningPresence(online: false))
  static let relayBlink = OpeningEvent.presence(OpeningPresence(online: false, reconnecting: true))
  static let directNoEmbed = OpeningEvent.presence(OpeningPresence(online: true, via: .direct))
  static let localDrop = OpeningEvent.presence(OpeningPresence(embedPort: 27319, online: false, reconnecting: true, via: .direct))
  static let hub = OpeningEvent.probe(ports: [27319])
  static let none = OpeningEvent.probe(ports: nil)

  static func run(_ events: [OpeningEvent], hasSnapshot: Bool = true) -> OpeningState {
    events.reduce(OpeningState()) { $0.step($1, hasSnapshot: hasSnapshot) }
  }

  static let cases: [(String, [OpeningEvent], Want)] = [
    ("nothing known yet keeps the loader", [], (.probing, .loader, nil, false)),
    ("a probed hub waits for its editor without mounting one here", [hub], (.local, .loader, nil, false)),
    ("the local pipe going live pins its port behind the loader", [hub, localLive], (.local, .loader, 27319, false)),
    ("presence before the probe settles is used once the probe does", [localLive, hub], (.local, .loader, 27319, false)),
    ("the local editor painting is the reveal", [hub, localLive, .localPainted], (.settled, .local, 27319, false)),
    ("painting before a port is pinned is ignored", [hub, .localPainted], (.local, .loader, nil, false)),
    ("a local editor that does not paint in time gives way to the relay editor", [hub, localLive, .cap], (.relay, .loader, nil, true)),
    ("a local editor painting after its cap is not shown", [hub, localLive, .cap, .localPainted], (.relay, .loader, nil, true)),
    ("every local port failing over to the relay moves to the relay at once", [hub, relayOnline], (.relay, .loader, nil, true)),
    ("a local hub that cannot embed this type opens the editor drawn here", [hub, directNoEmbed], (.relay, .loader, nil, true)),
    ("a local pipe dropping while waiting keeps waiting", [hub, localLive, localDrop], (.local, .loader, 27319, false)),
    ("no probe goes to the relay", [none], (.relay, .loader, nil, false)),
    ("a probe with no answering port goes to the relay", [.probe(ports: [])], (.relay, .loader, nil, false)),
    ("the relay online mounts the editor behind the loader", [none, relayOnline], (.relay, .loader, nil, true)),
    ("on the relay path a local pipe with an embed still opens the editor drawn here", [none, localLive], (.relay, .loader, nil, true)),
    ("the relay editor painting is the reveal", [none, relayOnline, .editorPainted], (.settled, .editor, nil, true)),
    ("the computer offline shows the snapshot at once", [none, relayOffline], (.settled, .snapshot, nil, false)),
    ("a relay blink is not offline", [none, relayBlink], (.relay, .loader, nil, false)),
    ("a relay editor that does not paint in time shows the snapshot", [none, relayOnline, .cap], (.settled, .snapshot, nil, true)),
    ("an editor painting after the snapshot showed takes over once", [none, relayOnline, .cap, .editorPainted], (.settled, .editor, nil, true)),
    ("the computer coming online after the offline snapshot mounts the editor behind it", [none, relayOffline, relayOnline], (.settled, .snapshot, nil, true)),
    ("a hub that shows up after the relay editor took over is not switched to", [none, relayOnline, .editorPainted, localLive], (.settled, .editor, nil, true)),
    ("a shown local editor that dies gives way to the editor drawn here at once", [hub, localLive, .localPainted, relayOnline, .localLost], (.settled, .editor, nil, true)),
    ("a shown local editor that dies while the computer is offline gives way to the snapshot", [hub, localLive, .localPainted, relayOffline, .localLost], (.settled, .snapshot, nil, false)),
    ("a local editor that dies before painting moves to the relay", [hub, localLive, .localLost], (.relay, .loader, nil, true)),
    ("a local pipe dropping after the local editor showed changes nothing", [hub, localLive, .localPainted, localDrop, relayOffline], (.settled, .local, 27319, false)),
  ]

  static func check(_ state: OpeningState, _ want: Want, _ name: String) {
    #expect(state.stage == want.stage, "\(name)")
    #expect(state.show == want.show, "\(name)")
    #expect(state.localPort == want.localPort, "\(name)")
    #expect(state.editor == want.editor, "\(name)")
  }

  @Test func everyOpeningCaseTheWebHas() {
    for (name, events, want) in Self.cases { Self.check(Self.run(events), want, name) }
  }

  @Test func withoutASnapshotTheCapShowsTheEditorDrawnHere() {
    Self.check(Self.run([Self.none, Self.relayOnline, .cap], hasSnapshot: false), (.settled, .editor, nil, true), "")
  }

  @Test func withoutASnapshotAndNoEditorTheCapKeepsTheLoader() {
    Self.check(Self.run([Self.none, .cap], hasSnapshot: false), (.relay, .loader, nil, false), "")
  }

  @Test func anEditorThatCannotLoadShowsTheSnapshotAndTakesOverIfItLoadsLater() {
    Self.check(Self.run([Self.none, Self.relayOnline, .editorFailed]), (.settled, .snapshot, nil, true), "")
    Self.check(Self.run([Self.none, Self.relayOnline, .editorFailed, .editorPainted]), (.settled, .editor, nil, true), "")
  }

  @Test func anEditorThatCannotLoadWithoutASnapshotShowsItsOwnPage() {
    Self.check(Self.run([Self.none, Self.relayOnline, .editorFailed], hasSnapshot: false), (.settled, .editor, nil, true), "")
  }

  @Test func anEditorThatFailsAfterItTookOverStays() {
    Self.check(Self.run([Self.none, Self.relayOnline, .editorPainted, .editorFailed]), (.settled, .editor, nil, true), "")
  }

  @Test func withoutASnapshotTheComputerOfflineStillSettles() {
    Self.check(Self.run([Self.none, Self.relayOffline], hasSnapshot: false), (.settled, .snapshot, nil, false), "")
  }
}
