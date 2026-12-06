import Foundation

public struct FlowExit: Equatable, Sendable {
  public var edge: String
  public var label: String?
  public var target: String
  public var isCondition: Bool
}

public struct FlowBranch: Equatable, Sendable {
  public var condition: String
  public var text: String
  public var exits: [FlowExit]
}

public struct FlowOutlineRow: Equatable, Sendable {
  public enum Kind: Equatable, Sendable {
    case board(String)
    case condition(String)
    case branch(String?)
    case edge(String)
    case revisit(String)
  }

  public var kind: Kind
  public var depth: Int

  public init(kind: Kind, depth: Int) {
    self.kind = kind
    self.depth = depth
  }
}

public struct ArtboardFlow: Sendable {
  public let canvas: CanvasSpec
  public let page: String
  private let edges: [(id: String, edge: EdgeSpec)]

  public init(canvas: CanvasSpec, page: String) {
    self.canvas = canvas
    self.page = page
    let here = { (node: String) in
      canvas.boards[node]?.page == page || (canvas.notes[node]?.kind == .condition && canvas.notes[node]?.page == page)
    }
    edges = canvas.edges
      .filter { here($0.value.from) && here($0.value.to) }
      .map { (id: $0.key, edge: $0.value) }
      .sorted { $0.id < $1.id }
  }

  public var hasFlow: Bool { !edges.isEmpty }

  public func isFlowBoard(_ board: String) -> Bool {
    canvas.boards[board] != nil && edges.contains { $0.edge.from == board || $0.edge.to == board }
  }

  public var starts: [String] {
    let targets = Set(edges.map(\.edge.to))
    return flowBoards.filter { board in !targets.contains(board) && edges.contains { $0.edge.from == board } }
  }

  public func start(focus: String?) -> String? {
    if let focus, isFlowBoard(focus) { return focus }
    return starts.first ?? flowBoards.first
  }

  public func exits(from node: String) -> [FlowExit] {
    edges
      .filter { $0.edge.from == node }
      .map { FlowExit(edge: $0.id, label: $0.edge.label, target: $0.edge.to, isCondition: isCondition($0.edge.to)) }
      .sorted { lhs, rhs in
        let a = position(lhs.target), b = position(rhs.target)
        return a.y != b.y ? a.y < b.y : a.x != b.x ? a.x < b.x : lhs.edge < rhs.edge
      }
  }

  public func branch(_ condition: String) -> FlowBranch? {
    guard isCondition(condition), let note = canvas.notes[condition] else { return nil }
    return FlowBranch(condition: condition, text: note.text, exits: exits(from: condition))
  }

  public func target(of edge: String) -> String? {
    edges.first { $0.id == edge }?.edge.to
  }

  public func exit(_ edge: String) -> FlowExit? {
    guard let found = edges.first(where: { $0.id == edge }) else { return nil }
    return FlowExit(edge: found.id, label: found.edge.label, target: found.edge.to, isCondition: isCondition(found.edge.to))
  }

  public func hotspotEdges(for board: String) -> Set<String> {
    var allowed = Set<String>()
    var seen = Set<String>()
    func follow(_ node: String) {
      for exit in exits(from: node) where !allowed.contains(exit.edge) {
        allowed.insert(exit.edge)
        if exit.isCondition, seen.insert(exit.target).inserted { follow(exit.target) }
      }
    }
    follow(board)
    return allowed
  }

  public func outline(from start: String) -> [FlowOutlineRow] {
    var rows: [FlowOutlineRow] = []
    var seen = Set<String>()
    func visit(_ node: String, _ depth: Int) {
      guard seen.insert(node).inserted else {
        rows.append(FlowOutlineRow(kind: .revisit(node), depth: depth))
        return
      }
      let exits = exits(from: node)
      if isCondition(node) {
        rows.append(FlowOutlineRow(kind: .condition(node), depth: depth))
        for exit in exits {
          rows.append(FlowOutlineRow(kind: .branch(exit.label), depth: depth + 1))
          visit(exit.target, depth + 1)
        }
        return
      }
      rows.append(FlowOutlineRow(kind: .board(node), depth: depth))
      if exits.count == 1, let exit = exits.first {
        if let label = exit.label { rows.append(FlowOutlineRow(kind: .edge(label), depth: depth)) }
        visit(exit.target, depth)
        return
      }
      for exit in exits {
        rows.append(FlowOutlineRow(kind: .branch(exit.label), depth: depth + 1))
        visit(exit.target, depth + 1)
      }
    }
    visit(start, 0)
    return rows
  }

  private var flowBoards: [String] {
    Set(edges.flatMap { [$0.edge.from, $0.edge.to] })
      .filter { canvas.boards[$0] != nil }
      .sorted { lhs, rhs in
        let a = position(lhs), b = position(rhs)
        return a.y != b.y ? a.y < b.y : a.x != b.x ? a.x < b.x : lhs < rhs
      }
  }

  private func isCondition(_ node: String) -> Bool {
    canvas.notes[node]?.kind == .condition
  }

  private func position(_ node: String) -> (x: Double, y: Double) {
    if let rect = canvas.boards[node]?.rect { return (rect.x, rect.y) }
    let note = canvas.notes[node]
    return (note?.x ?? 0, note?.y ?? 0)
  }
}

public struct FlowWalk: Equatable, Sendable {
  public private(set) var current: String
  public private(set) var history: [String] = []
  public private(set) var visited: Set<String>

  public init(start: String) {
    current = start
    visited = [start]
  }

  public var step: Int { history.count + 1 }

  public mutating func go(to board: String) {
    history.append(current)
    current = board
    visited.insert(board)
  }

  @discardableResult
  public mutating func back() -> Bool {
    guard let previous = history.popLast() else { return false }
    current = previous
    return true
  }

  public mutating func restart(at start: String) {
    current = start
    history = []
    visited = [start]
  }
}
