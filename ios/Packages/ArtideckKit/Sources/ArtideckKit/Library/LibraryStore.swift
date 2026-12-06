import Foundation

public protocol SpaceMemory: Sendable {
  func space(for login: String) -> String?
  func remember(_ space: String?, for login: String)
}

@MainActor
public final class LibraryStore {
  public enum State: Equatable, Sendable {
    case loading
    case failed(CloudError)
    case loaded
  }

  public private(set) var state: State = .loading
  public private(set) var spaces: [Space] = []
  public private(set) var space: Space?
  public private(set) var items: [LibraryItem] = []
  public var project: ProjectFilter? { didSet { onChange?() } }
  public var query = "" { didSet { onChange?() } }
  public var typeName: (ArtifactType) -> String = { $0.rawValue }
  public var onChange: (() -> Void)?
  public var onSignedOut: (() -> Void)?

  private let client: CloudClient
  private let login: String
  private let memory: SpaceMemory
  private var generation = 0

  public init(client: CloudClient, login: String, memory: SpaceMemory) {
    self.client = client
    self.login = login
    self.memory = memory
  }

  public var layout: LibraryLayout? {
    guard state == .loaded, let space else { return nil }
    return LibraryLayout(items: items, space: space, project: project, query: query, typeName: typeName)
  }

  public func load() async {
    generation += 1
    let run = generation
    do {
      let spaces = try await client.spaces()
      guard run == generation else { return }
      guard let chosen = choose(from: spaces) else { throw CloudError.unreadable }
      let items = try await client.library(space: chosen.kind == .personal ? nil : chosen.id)
      guard run == generation else { return }
      self.spaces = Self.ordered(spaces)
      if space?.id != chosen.id { project = nil }
      space = chosen
      self.items = items
      state = .loaded
      onChange?()
    } catch let error as CloudError {
      fail(error, run: run)
    } catch {
      fail(.unreadable, run: run)
    }
  }

  public func select(space id: String) async {
    guard let chosen = spaces.first(where: { $0.id == id }) else { return }
    generation += 1
    let run = generation
    memory.remember(chosen.kind == .personal ? nil : chosen.id, for: login)
    space = chosen
    project = nil
    items = []
    state = .loading
    onChange?()
    do {
      let items = try await client.library(space: chosen.kind == .personal ? nil : chosen.id)
      guard run == generation else { return }
      self.items = items
      state = .loaded
      onChange?()
    } catch {
      fail(error, run: run)
    }
  }

  private static func ordered(_ spaces: [Space]) -> [Space] {
    spaces.filter { $0.kind == .personal } + spaces.filter { $0.kind != .personal }.sorted {
      ($0.name ?? $0.slug ?? $0.id).localizedStandardCompare($1.name ?? $1.slug ?? $1.id) == .orderedAscending
    }
  }

  private func choose(from spaces: [Space]) -> Space? {
    guard let personal = spaces.first(where: { $0.kind == .personal }) ?? spaces.first else { return nil }
    guard let remembered = memory.space(for: login) else { return personal }
    if let team = spaces.first(where: { $0.id == remembered }) { return team }
    memory.remember(nil, for: login)
    return personal
  }

  private func fail(_ error: CloudError, run: Int) {
    guard run == generation else { return }
    if error == .signInRequired {
      onSignedOut?()
      return
    }
    if state != .loaded {
      state = .failed(error)
      onChange?()
    }
  }
}
