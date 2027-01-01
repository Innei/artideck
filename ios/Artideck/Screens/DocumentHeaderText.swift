import ArtideckKit
import Foundation

/// The words of the line a document's page shows above its title: the page draws them, the app says them.
enum DocumentHeaderText {
  static func header(for artifact: Artifact, status: DocumentStatusLine?) -> HostHeader {
    HostHeader(kind: String(localized: "kind.document"), meta: meta(for: artifact), status: status.map(pill))
  }

  /// "v3 · Published Dec 4", or that it is not published.
  static func meta(for artifact: Artifact) -> String {
    guard artifact.published else { return String(localized: "document.meta.unpublished") }
    var parts: [String] = []
    if let version = artifact.version { parts.append("v\(version)") }
    if let date = ArtifactMeta.date(artifact.updatedAt) {
      parts.append(String(localized: "document.meta.published \(date.formatted(.dateTime.month().day()))"))
    }
    return parts.joined(separator: " · ")
  }

  static func pill(_ line: DocumentStatusLine) -> HostHeader.Status {
    let copy: String? = switch line.copy {
    case .published: String(localized: "document.status.published")
    case .liveReadOnly: String(localized: "document.status.readOnly")
    case .kept(let date) where line.reason == .connecting: String(localized: "document.status.keptFirst \(stamp(date))")
    case .kept(let date): String(localized: "document.status.kept \(stamp(date))")
    case nil: nil
    }
    return HostHeader.Status(tone: line.tone, text: [reason(line.reason), copy].compactMap(\.self).joined(separator: " · "))
  }

  private static func reason(_ reason: DocumentStatusLine.Reason) -> String {
    switch reason {
    case .live(let machine?): String(localized: "live.on \(machine)")
    case .live(nil): String(localized: "live.on")
    case .connecting: String(localized: "document.status.connecting")
    case .offline: String(localized: "document.status.offline")
    case .refused(.full): String(localized: "document.status.full")
    case .refused(.paused): String(localized: "document.status.paused")
    case .refused(.subscription): String(localized: "document.status.subscription")
    case .updateApp: String(localized: "document.status.updateApp")
    case .updateComputer: String(localized: "document.status.updateComputer")
    }
  }

  private static func stamp(_ date: Date) -> String {
    date.formatted(.dateTime.month().day().hour().minute())
  }
}
