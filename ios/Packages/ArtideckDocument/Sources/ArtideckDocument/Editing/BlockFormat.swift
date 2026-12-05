import Lexical
import LexicalListPlugin

public enum BlockFormat: Equatable, Sendable {
  case paragraph
  case heading(Int)
  case quote
  case list(ordered: Bool)

  @MainActor
  public func apply(to editor: Editor) throws {
    if case .list(let ordered) = self {
      try Self.toggleList(ordered ? .number : .bullet, editor: editor)
      return
    }
    try editor.update {
      guard let selection = try getSelection() as? RangeSelection else { return }
      for list in try Self.blocks(in: selection).compactMap({ $0 as? ListNode }) {
        try Self.unwrap(list)
      }
      guard let selection = try getSelection() as? RangeSelection else { return }
      let target = try Self.blocks(in: selection).allSatisfy(matches) ? BlockFormat.paragraph : self
      setBlocksType(selection: selection) { target.make() }
    }
  }

  @MainActor
  public static func current(in editor: Editor) -> BlockFormat? {
    var found: BlockFormat?
    try? editor.read {
      guard let selection = try getSelection() as? RangeSelection, let block = try blocks(in: selection).first else { return }
      found = format(of: block)
    }
    return found
  }

  private func make() -> ElementNode {
    switch self {
    case .heading(let level): createHeadingNode(headingTag: HeadingTagType(rawValue: "h\(min(max(level, 1), 6))") ?? .h2)
    case .quote: createQuoteNode()
    default: createParagraphNode()
    }
  }

  private func matches(_ block: Node) -> Bool {
    Self.format(of: block) == self
  }

  private static func format(of block: Node) -> BlockFormat? {
    switch block {
    case let heading as HeadingNode: .heading(DocumentOutline.level(heading.getTag()))
    case is QuoteNode: .quote
    case let list as ListNode: .list(ordered: list.getListType() == .number)
    case is ParagraphNode: .paragraph
    default: nil
    }
  }

  static func blocks(in selection: RangeSelection) throws -> [Node] {
    var seen = Set<NodeKey>()
    var blocks: [Node] = []
    for node in try selection.getNodes() + [selection.anchor.getNode(), selection.focus.getNode()] {
      guard let block = topLevel(node), !EditLock.isLocked(block), seen.insert(block.getKey()).inserted else { continue }
      blocks.append(block)
    }
    return blocks
  }

  private static func topLevel(_ node: Node) -> Node? {
    var current = node
    while let parent = current.getParent() {
      if parent is RootNode { return current }
      current = parent
    }
    return nil
  }

  @MainActor
  private static func toggleList(_ type: ListType, editor: Editor) throws {
    var removed = false
    try editor.update {
      guard let selection = try getSelection() as? RangeSelection else { return }
      let blocks = try blocks(in: selection)
      let lists = blocks.compactMap { $0 as? ListNode }
      guard !blocks.isEmpty, lists.count == blocks.count, lists.allSatisfy({ $0.getListType() == type }) else { return }
      for list in lists { try unwrap(list) }
      removed = true
    }
    if !removed { try insertList(editor: editor, listType: type) }
  }

  static func unwrap(_ list: ListNode) throws {
    var anchor: Node = list
    for paragraph in try paragraphs(of: list) {
      anchor = try anchor.insertAfter(nodeToInsert: paragraph)
    }
    try list.remove()
  }

  private static func paragraphs(of list: ListNode) throws -> [ParagraphNode] {
    var result: [ParagraphNode] = []
    for case let item as ListItemNode in list.getChildren() {
      let paragraph = createParagraphNode()
      var nested: [ListNode] = []
      for child in item.getChildren() {
        if let sub = child as? ListNode { nested.append(sub) } else { try paragraph.append([child]) }
      }
      if !paragraph.getChildren().isEmpty || nested.isEmpty { result.append(paragraph) }
      for sub in nested { result += try paragraphs(of: sub) }
    }
    return result
  }
}
