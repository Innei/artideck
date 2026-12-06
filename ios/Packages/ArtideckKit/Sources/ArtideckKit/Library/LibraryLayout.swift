import Foundation

public enum ProjectFilter: Hashable, Sendable {
  case named(String)
  case unassigned

  init(_ project: String?) {
    self = project.map(ProjectFilter.named) ?? .unassigned
  }
}

public struct ProjectCount: Hashable, Sendable {
  public let project: ProjectFilter
  public let count: Int

  public init(project: ProjectFilter, count: Int) {
    self.project = project
    self.count = count
  }
}

public struct LibraryLayout: Sendable {
  public let waiting: [LibraryItem]
  public let recent: [LibraryItem]
  public let projects: [ProjectCount]
  public let searching: Bool
  public let link: ArtifactLink?

  public init(items: [LibraryItem], space: Space, project: ProjectFilter? = nil, query: String = "") {
    let showsUnpublished = space.kind == .personal && space.paid
    let visible = items
      .filter { $0.published || showsUnpublished }
      .sorted { $0.updatedAt > $1.updatedAt }
    projects = Self.counts(visible)
    let scoped = project.map { filter in visible.filter { ProjectFilter($0.project) == filter } } ?? visible
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    searching = !text.isEmpty
    if searching {
      link = Self.link(in: text)
      waiting = []
      recent = link == nil ? scoped.filter { ($0.title ?? "").localizedCaseInsensitiveContains(text) } : []
    } else {
      link = nil
      waiting = scoped.filter { $0.waiting > 0 }
      recent = scoped.filter { $0.waiting == 0 }
    }
  }

  private static func counts(_ visible: [LibraryItem]) -> [ProjectCount] {
    var order: [ProjectFilter] = []
    var counts: [ProjectFilter: Int] = [:]
    for item in visible {
      let key = ProjectFilter(item.project)
      if counts[key] == nil { order.append(key) }
      counts[key, default: 0] += 1
    }
    let named = order.filter { $0 != .unassigned } + order.filter { $0 == .unassigned }
    return named.map { ProjectCount(project: $0, count: counts[$0]!) }
  }

  private static func link(in text: String) -> ArtifactLink? {
    if let link = ArtifactLink(text: text) { return link }
    guard text.lowercased().hasPrefix("\(Cloud.host)/") else { return nil }
    return URL(string: "https://\(text)").flatMap(ArtifactLink.init(url:))
  }
}

extension LibraryItem {
  public func displayTitle(typeName: String) -> String {
    if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
    return "\(typeName) \(id.prefix(6))"
  }
}
