import ArtideckKit
import Foundation
import Testing

struct DocumentStatusLineTests {
  private let savedAt = Date(timeIntervalSince1970: 1_798_000_000)

  @Test func whileItDialsOnlyAKeptCopyIsNamed() {
    #expect(DocumentStatusLine.of(.connecting, showing: .published) == .init(tone: .busy, reason: .connecting, copy: nil))
    #expect(DocumentStatusLine.of(.connecting, showing: .nothing).copy == nil)
    #expect(DocumentStatusLine.of(.connecting, showing: .kept(savedAt)).copy == .kept(savedAt))
  }

  @Test func offlineNamesTheCopyOnScreen() {
    #expect(DocumentStatusLine.of(.offline, showing: .published) == .init(tone: .idle, reason: .offline, copy: .published))
    #expect(DocumentStatusLine.of(.offline, showing: .kept(savedAt)).copy == .kept(savedAt))
  }

  @Test func liveNamesNoCopy() {
    #expect(DocumentStatusLine.of(.editing(machine: "Studio"), showing: .kept(savedAt)) == .init(tone: .live, reason: .live(machine: "Studio"), copy: nil))
  }

  @Test func refusedIsAWarningOverTheCopyOnScreen() {
    #expect(DocumentStatusLine.of(.refused(.paused), showing: .published) == .init(tone: .warn, reason: .refused(.paused), copy: .published))
    #expect(DocumentStatusLine.of(.refused(.full), showing: .kept(savedAt)).copy == .kept(savedAt))
  }

  /// The computer is there, so the page shows its live copy, only read-only: never an older one.
  @Test func outOfDateShowsTheLiveCopyReadOnly() {
    #expect(DocumentStatusLine.of(.readOnly(.updateApp), showing: .kept(savedAt)) == .init(tone: .warn, reason: .updateApp, copy: .liveReadOnly))
    #expect(DocumentStatusLine.of(.readOnly(.updateComputer), showing: .published) == .init(tone: .warn, reason: .updateComputer, copy: .liveReadOnly))
  }
}
