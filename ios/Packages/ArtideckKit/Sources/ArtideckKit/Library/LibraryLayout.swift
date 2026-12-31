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
  public let recent: [LibraryItem]
  public let projects: [ProjectCount]
  public let searching: Bool
  public let link: ArtifactLink?
  /// Unpublished items this space leaves out: only a paid personal space lists them.
  public let hiddenUnpublished: Int

  public init(
    items: [LibraryItem],
    space: Space,
    project: ProjectFilter? = nil,
    query: String = "",
    typeName: (ArtifactType) -> String = { $0.rawValue }
  ) {
    let showsUnpublished = space.kind == .personal && space.paid
    hiddenUnpublished = showsUnpublished ? 0 : items.filter { !$0.published }.count
    let visible = items
      .filter { $0.published || showsUnpublished }
      .sorted { $0.updatedAt > $1.updatedAt }
    projects = Self.counts(visible)
    let scoped = project.map { filter in visible.filter { ProjectFilter($0.project) == filter } } ?? visible
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
    searching = !text.isEmpty
    link = searching ? Self.link(in: text) : nil
    if !searching {
      recent = scoped
    } else if link == nil {
      recent = scoped.filter { $0.displayTitle(typeName: typeName($0.type)).localizedCaseInsensitiveContains(text) }
    } else {
      recent = []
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
    return URL(string: "https://\(text)").flatMap { ArtifactLink(url: $0) }
  }
}

extension LibraryItem {
  public func displayTitle(typeName: String) -> String {
    if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
    return "\(typeName) \(id.prefix(6))"
  }
}
