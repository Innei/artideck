import Foundation

/// The line the app puts above a document's title: its kind and version, and a pill saying where the copy shown comes from.
public struct HostHeader: Equatable, Sendable {
  public enum Tone: String, Sendable {
    case live, idle, warn, busy
  }

  public struct Status: Equatable, Sendable {
    public let tone: Tone
    public let text: String
    public init(tone: Tone, text: String) {
      self.tone = tone
      self.text = text
    }
  }

  public let kind: String
  public let meta: String
  public let status: Status?

  public init(kind: String, meta: String, status: Status? = nil) {
    self.kind = kind
    self.meta = meta
    self.status = status
  }

  var json: JSONValue {
    var header: [String: JSONValue] = ["kind": .string(kind), "meta": .string(meta)]
    if let status { header["status"] = ["tone": .string(status.tone.rawValue), "text": .string(status.text)] }
    return .object(header)
  }
}

/// What the status pill of a live document says, before it is put in words: why it is (or is not) live, and which copy shows.
public struct DocumentStatusLine: Equatable, Sendable {
  public enum Reason: Equatable, Sendable {
    case live(machine: String?)
    case connecting
    case offline
    case refused(RelayPresence.Rejection)
    case updateApp
    case updateComputer
  }

  /// The copy the page shows while it is not live.
  public enum Copy: Equatable, Sendable {
    case published
    /// The live copy, read-only: the computer is there but this app and it cannot edit together.
    case liveReadOnly
    /// The live copy kept from last time, as of this moment.
    case kept(Date)
  }

  /// What the page has on screen, as far as the pill is concerned.
  public enum Showing: Equatable, Sendable {
    case published
    case kept(Date)
    /// Nothing yet: the page waits for the hub, or the notice covers it.
    case nothing
  }

  public let tone: HostHeader.Tone
  public let reason: Reason
  public let copy: Copy?

  public init(tone: HostHeader.Tone, reason: Reason, copy: Copy?) {
    self.tone = tone
    self.reason = reason
    self.copy = copy
  }

  public static func of(_ status: LiveStatus, showing: Showing) -> DocumentStatusLine {
    let copy: Copy? = switch showing {
    case .published: .published
    case .kept(let date): .kept(date)
    case .nothing: nil
    }
    switch status {
    case .editing(let machine):
      return DocumentStatusLine(tone: .live, reason: .live(machine: machine), copy: nil)
    case .connecting:
      // While it dials, only a copy kept from last time is worth naming: the published one needs no word.
      guard case .kept(let date) = showing else { return DocumentStatusLine(tone: .busy, reason: .connecting, copy: nil) }
      return DocumentStatusLine(tone: .busy, reason: .connecting, copy: .kept(date))
    case .offline:
      return DocumentStatusLine(tone: .idle, reason: .offline, copy: copy)
    case .refused(let rejection):
      return DocumentStatusLine(tone: .warn, reason: .refused(rejection), copy: copy)
    case .readOnly(.updateApp):
      return DocumentStatusLine(tone: .warn, reason: .updateApp, copy: .liveReadOnly)
    case .readOnly:
      return DocumentStatusLine(tone: .warn, reason: .updateComputer, copy: .liveReadOnly)
    }
  }
}
