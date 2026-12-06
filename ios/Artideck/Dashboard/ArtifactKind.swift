import ArtideckKit
import Foundation

enum ArtifactKind {
  static func symbol(_ type: ArtifactType) -> String {
    switch type {
    case .document: "doc.text"
    case .verify: "checkmark.seal"
    case .artboard: "square.grid.2x2"
    case .html: "chevron.left.forwardslash.chevron.right"
    case .slides: "rectangle.on.rectangle"
    case .report: "chart.xyaxis.line"
    case .whiteboard: "scribble"
    case .storyboard: "film"
    case .other: "doc"
    }
  }

  static func name(_ type: ArtifactType) -> String {
    switch type {
    case .document: String(localized: "kind.document")
    case .verify: String(localized: "kind.verify")
    case .artboard: String(localized: "kind.artboard")
    case .html: String(localized: "kind.html")
    case .slides: String(localized: "kind.slides")
    case .report: String(localized: "kind.report")
    case .whiteboard: String(localized: "kind.whiteboard")
    case .storyboard: String(localized: "kind.storyboard")
    case .other: String(localized: "kind.other")
    }
  }

  static func when(_ updatedAt: String) -> String? {
    let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    guard let date = (try? fractional.parse(updatedAt)) ?? (try? Date.ISO8601FormatStyle().parse(updatedAt)) else { return nil }
    return RelativeDateTimeFormatter().localizedString(for: date, relativeTo: .now)
  }

  static func repository(_ project: String) -> String {
    project.split(separator: "/").last.map(String.init) ?? project
  }
}

final class DefaultsSpaceMemory: SpaceMemory, @unchecked Sendable {
  private let defaults = UserDefaults.standard

  func space(for login: String) -> String? {
    defaults.string(forKey: "dashboard.space.\(login)")
  }

  func remember(_ space: String?, for login: String) {
    defaults.set(space, forKey: "dashboard.space.\(login)")
  }
}
