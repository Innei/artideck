import ArtideckKit
import Foundation
import Lexical
import Loro

@MainActor
public final class LoroBinding {
  public static let treeName = "lexical"
  static let textKey = "#text"
  static let agentPrefix = "agent:"

  public let doc: LoroDoc
  public var onError: ((Error) -> Void)?
  public var onLocalChange: (() -> Void)?
  public var commitMessage: String?
  private let editor: Editor
  private let tree: LoroTree
  private let codec: LoroCodec
  private let agentWindow: TimeInterval
  private var keyToId: [NodeKey: TreeId] = [:]
  private var idToKey: [TreeId: NodeKey] = [:]
  // Each peer may register different classes for one type whose JSON disagree; writing only
  // this peer's own prop changes against what it last synced stops peers overwriting each other.
  private var synced: [NodeKey: [String: JSONValue]] = [:]
  private var readBaseline: [TreeId: JSONValue] = [:]
  private var unreadable: Set<TreeId> = []
  private var removeListener: Editor.RemovalHandler?

  public init(
    editor: Editor,
    doc: LoroDoc,
    codec: LoroCodec = LoroCodec(),
    commitMessage: String? = nil,
    agentWindow: TimeInterval = 15
  ) throws {
    self.editor = editor
    self.doc = doc
    self.codec = codec
    self.commitMessage = commitMessage
    self.agentWindow = agentWindow
    tree = doc.getTree(id: Self.treeName)
    tree.enableFractionalIndex(jitter: 0)
    if tree.roots().isEmpty {
      try push(editor.getEditorState())
    } else {
      try pull()
    }
    removeListener = editor.registerUpdateListener { [weak self] active, _, dirty in
      guard !dirty.isEmpty else { return }
      MainActor.assumeIsolated {
        guard let self else { return }
        do { try self.push(active) } catch { self.onError?(error) }
      }
    }
  }

  public func dispose() {
    removeListener?()
    removeListener = nil
  }

  public var lineage: String? {
    tree.roots().first.map { "\($0.counter)@\($0.peer)" }
  }

  public func id(of key: NodeKey) -> TreeId? { keyToId[key] }

  public func key(of id: TreeId) -> NodeKey? { idToKey[id] }

  @discardableResult
  public func `import`(_ bytes: Data) throws -> Bool {
    let status = try doc.import(bytes: bytes)
    let agent = hasLiveAgentChange(status)
    try pull()
    return agent
  }

  private func link(_ key: NodeKey, _ id: TreeId) {
    if let previous = keyToId[key] { idToKey[previous] = nil }
    if let previous = idToKey[id] { keyToId[previous] = nil }
    keyToId[key] = id
    idToKey[id] = key
  }

  private func alive(_ id: TreeId?) -> TreeId? {
    guard let id, tree.contains(target: id), (try? tree.isNodeDeleted(target: id)) == false else { return nil }
    return id
  }

  private func children(of id: TreeId) -> [TreeId] {
    tree.children(parent: .node(id: id)) ?? []
  }

  private func props(of node: Node, json: JSONValue) -> [String: JSONValue] {
    var props = codec.restore(json).object ?? [:]
    if props.removeValue(forKey: "children") != nil || node is ElementNode {
      for key in NodeJSON.localKeys { props[key] = nil }
    }
    if node is TextNode { props["text"] = nil }
    return props
  }

  private func storedProps(_ data: LoroMap) -> [String: JSONValue] {
    var props = JSONValue(data.getDeepValue()).object ?? [:]
    props[Self.textKey] = nil
    for key in NodeJSON.localKeys { props[key] = nil }
    return props
  }

  private func keepSubtree(_ id: TreeId, _ visited: inout Set<TreeId>) {
    visited.insert(id)
    for child in children(of: id) { keepSubtree(child, &visited) }
  }

  private func write(_ props: [String: JSONValue], key: NodeKey, text: String?, to id: TreeId) throws {
    let data = try tree.getMeta(target: id)
    let previous = synced[key] ?? [:]
    var wrote = false
    for name in Set(previous.keys).union(props.keys) {
      let value = props[name]
      let stored = data.get(key: name)?.asValue().map(JSONValue.init)
      if previous[name] == value, value == nil || stored != nil { continue }
      if let value {
        if stored != value {
          try data.insert(key: name, v: value.loro)
          wrote = true
        }
      } else if stored != nil {
        try data.delete(key: name)
        wrote = true
      }
    }
    synced[key] = props
    if wrote { readBaseline[id] = .object(storedProps(data)) }
    if let text {
      let container = try data.getOrCreateTextContainer(key: Self.textKey, child: LoroText())
      if container.toString() != text {
        try container.update(s: text, options: UpdateOptions(timeoutMs: nil, useRefinedDiff: false))
      }
    }
  }

  private func writeChildren(_ parent: ElementNode, json: [JSONValue], parentId: TreeId, visited: inout Set<TreeId>) throws {
    let nodes = parent.getChildren()
    let editorIds = Set(nodes.compactMap { keyToId[$0.getKey()] })
    var order = children(of: parentId)
    var keptAfter: [TreeId?: [TreeId]] = [:]
    var anchor: TreeId?
    for sibling in order {
      if unreadable.contains(sibling) {
        keptAfter[anchor, default: []].append(sibling)
        keepSubtree(sibling, &visited)
      } else if editorIds.contains(sibling) {
        anchor = sibling
      }
    }
    var index = 0
    func place(_ id: TreeId) throws {
      if index < order.count, order[index] == id {
        index += 1
        return
      }
      try tree.movTo(target: id, parent: .node(id: parentId), to: UInt32(index))
      order = children(of: parentId)
      index += 1
    }
    for id in keptAfter[nil] ?? [] { try place(id) }
    for (position, node) in nodes.enumerated() {
      let id: TreeId
      if let existing = alive(keyToId[node.getKey()]) {
        try place(existing)
        id = existing
      } else {
        id = try tree.createAt(parent: .node(id: parentId), index: UInt32(index))
        order.insert(id, at: min(index, order.count))
        link(node.getKey(), id)
        index += 1
      }
      let created = !visited.contains(id) && children(of: id).isEmpty
      visited.insert(id)
      let json = position < json.count ? json[position] : try NodeJSON.encode(node)
      let props = props(of: node, json: json)
      try write(props, key: node.getKey(), text: (node as? TextNode)?.getTextPart(), to: id)
      if let type = props["type"]?.string, codec.atomic(type) {
        if created { try writeSubtree(codec.restore(json)["children"]?.array ?? [], under: id) }
        keepSubtree(id, &visited)
      } else if let element = node as? ElementNode {
        try writeChildren(element, json: json["children"]?.array ?? [], parentId: id, visited: &visited)
      }
      for kept in keptAfter[id] ?? [] { try place(kept) }
    }
  }

  private func writeSubtree(_ nodes: [JSONValue], under parentId: TreeId) throws {
    for (index, node) in nodes.enumerated() {
      var fields = node.object ?? [:]
      let nested = fields.removeValue(forKey: "children")?.array
      if nested != nil { for key in NodeJSON.localKeys { fields[key] = nil } }
      let text = NodeJSON.isTextLike(fields) ? fields.removeValue(forKey: "text")?.string : nil
      let id = try tree.createAt(parent: .node(id: parentId), index: UInt32(index))
      let data = try tree.getMeta(target: id)
      for (name, value) in fields { try data.insert(key: name, v: value.loro) }
      if let text { try data.getOrCreateTextContainer(key: Self.textKey, child: LoroText()).insert(pos: 0, s: text) }
      try writeSubtree(nested ?? [], under: id)
    }
  }

  // ponytail: full-tree walk per update, as on the web; switch to dirty nodes if long drafts lag
  private func push(_ state: EditorState) throws {
    let before = doc.oplogVv()
    try state.read {
      guard let root = getRoot() else { return }
      let json = try NodeJSON.encode(root)
      let rootId: TreeId
      if let existing = alive(keyToId[root.getKey()]) {
        rootId = existing
      } else {
        rootId = try tree.roots().first ?? tree.create(parent: .root)
        link(root.getKey(), rootId)
      }
      var visited: Set<TreeId> = [rootId]
      try write(props(of: root, json: json), key: root.getKey(), text: nil, to: rootId)
      try writeChildren(root, json: json["children"]?.array ?? [], parentId: rootId, visited: &visited)
      for id in tree.nodes() where !visited.contains(id) && alive(id) != nil {
        try tree.delete(target: id)
        if let key = idToKey.removeValue(forKey: id) { keyToId[key] = nil }
      }
    }
    doc.commitWith(options: CommitOptions(origin: nil, immediateRenew: true, timestamp: nil, commitMsg: commitMessage))
    if !doc.oplogVv().eq(other: before) { onLocalChange?() }
  }

  private func pull() throws {
    var failure: Error?
    try editor.update {
      do { try pullTree() } catch { failure = error }
    }
    if let failure { throw failure }
  }

  private func pullTree() throws {
    guard let rootId = tree.roots().first, let root = getRoot() else { return }
      link(root.getKey(), rootId)
      let stored = try storedProps(tree.getMeta(target: rootId))
      if stored["type"]?.string == "root", props(of: root, json: try NodeJSON.encode(root)) != stored {
        try root.setElementFields(
          direction: stored["direction"]?.string,
          format: stored["format"]?.string ?? "",
          indent: Int(stored["indent"]?.number ?? 0)
        )
      }
      var visited: Set<NodeKey> = [root.getKey()]
      try readChildren(root, of: rootId, parentType: "root", visited: &visited)
      for node in descendants(of: root) where !visited.contains(node.getKey()) && node.isAttached() {
        try node.remove()
      }
      if let latest = getRoot() { try resync(latest, json: NodeJSON.encode(latest)) }
  }

  private func resync(_ node: Node, json: JSONValue) throws {
    let props = props(of: node, json: json)
    synced[node.getKey()] = props
    guard let element = node as? ElementNode, let type = props["type"]?.string, !codec.atomic(type) else { return }
    let children = json["children"]?.array ?? []
    for (position, child) in element.getChildren().enumerated() where position < children.count {
      try resync(child, json: children[position])
    }
  }

  private func descendants(of node: ElementNode) -> [Node] {
    node.getChildren().flatMap { child in [child] + ((child as? ElementNode).map(descendants) ?? []) }
  }

  private func readChildren(_ parent: ElementNode, of parentId: TreeId, parentType: String, visited: inout Set<NodeKey>) throws {
    var index = 0
    for childId in children(of: parentId) {
      let read: (node: Node, type: String)
      do {
        read = try self.read(childId, parentType: parentType)
      } catch {
        unreadable.insert(childId)
        continue
      }
      unreadable.remove(childId)
      let node = read.node
      visited.insert(node.getKey())
      if parent.getChildAtIndex(index: index)?.getKey() != node.getKey() {
        if index == 0 {
          if let first = parent.getFirstChild() {
            try first.insertBefore(nodeToInsert: node)
          } else {
            try parent.append([node])
          }
        } else if let previous = parent.getChildAtIndex(index: index - 1) {
          try previous.insertAfter(nodeToInsert: node)
        }
      }
      if let element = node as? ElementNode, !codec.atomic(read.type) {
        try readChildren(element, of: childId, parentType: read.type, visited: &visited)
      }
      index += 1
    }
  }

  private func read(_ id: TreeId, parentType: String) throws -> (node: Node, type: String) {
    let data = try tree.getMeta(target: id)
    let stored = storedProps(data)
    guard let type = stored["type"]?.string else { throw LoroBindingError.undecodable("") }
    let text = NodeJSON.isTextLike(stored) ? (data.get(key: Self.textKey)?.asLoroText()?.toString() ?? "") : nil
    let atomic = codec.atomic(type)
    let target: JSONValue = atomic ? try deepJSON(id) : .object(stored)
    let baseline = atomic ? NodeJSON.canonical(target) : target
    let existing: Node? = idToKey[id].flatMap { getNodeByKey(key: $0) }
    if let existing, sameType(existing, type) {
      if let textNode = existing as? TextNode {
        var node = textNode
        if props(of: textNode, json: try NodeJSON.encode(textNode)) != stored {
          var fields = stored
          fields["text"] = .string(textNode.getTextPart())
          node = try replace(textNode, with: .object(fields), parentType: parentType, id: id) as? TextNode ?? textNode
        }
        try applyText(node, text ?? "", formerKey: textNode.getKey())
        return (node, type)
      }
      if readBaseline[id] == baseline || matches(existing, baseline, atomic: atomic) {
        readBaseline[id] = baseline
        return (existing, type)
      }
      readBaseline[id] = baseline
      return (try replace(existing, with: target, parentType: parentType, id: id), type)
    }
    var fields = target.object ?? [:]
    if let text { fields["text"] = .string(text) }
    if !atomic { fields["children"] = .array([]) }
    let created = try NodeJSON.decode(codec.prepare(.object(fields), parentType))
    readBaseline[id] = baseline
    link(created.getKey(), id)
    return (created, type)
  }

  private func sameType(_ node: Node, _ type: String) -> Bool {
    if node.type.rawValue == type { return true }
    guard codec.atomic(type), let json = try? NodeJSON.encode(node) else { return false }
    return codec.restore(json)["type"]?.string == type
  }

  private func matches(_ node: Node, _ baseline: JSONValue, atomic: Bool) -> Bool {
    guard let json = try? NodeJSON.encode(node) else { return false }
    if atomic { return NodeJSON.canonical(codec.restore(json)) == baseline }
    return .object(props(of: node, json: json)) == baseline
  }

  private func replace(_ node: Node, with json: JSONValue, parentType: String, id: TreeId) throws -> Node {
    var fields = json.object ?? [:]
    let element = node is ElementNode
    if element { fields["children"] = .array([]) }
    let replacement = try NodeJSON.decode(codec.prepare(.object(fields), parentType))
    try node.replace(replaceWith: replacement, includeChildren: element && replacement is ElementNode)
    link(replacement.getKey(), id)
    return replacement
  }

  private func applyText(_ node: TextNode, _ next: String, formerKey: NodeKey) throws {
    let previous = node.getTextPart()
    let key = node.getKey()
    guard previous != next || key != formerKey else { return }
    let selection = try getSelection() as? RangeSelection
    let points = [selection?.anchor, selection?.focus].compactMap { $0 }.filter {
      $0.type == .text && ($0.key == key || $0.key == formerKey)
    }
    let offsets = points.map { transformOffset(previous, next, $0.offset) }
    if previous != next { try node.setText(next) }
    for (point, offset) in zip(points, offsets) {
      point.updatePoint(key: key, offset: offset, type: .text)
    }
  }

  private func deepJSON(_ id: TreeId) throws -> JSONValue {
    let data = try tree.getMeta(target: id)
    var fields = storedProps(data)
    if NodeJSON.isTextLike(fields) {
      fields["text"] = .string(data.get(key: Self.textKey)?.asLoroText()?.toString() ?? "")
    }
    let nested = children(of: id)
    if !nested.isEmpty { fields["children"] = .array(try nested.map(deepJSON)) }
    return .object(fields)
  }

  private func hasLiveAgentChange(_ status: ImportStatus) -> Bool {
    let oldest = Date().timeIntervalSince1970 - agentWindow
    for (peer, span) in status.success {
      var counter = span.start
      while counter < span.end {
        guard let change = doc.getChange(id: Id(peer: peer, counter: counter)) else { break }
        if change.message?.hasPrefix(Self.agentPrefix) == true, Double(change.timestamp) >= oldest { return true }
        counter = change.id.counter + Int32(change.len)
      }
    }
    return false
  }
}
