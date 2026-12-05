import ArtideckKit
import Foundation
import Lexical
import UIKit

@MainActor
public final class EditLock {
  private var removals: [Editor.RemovalHandler] = []

  public init(editor: Editor) {
    for type in [CommandType.insertText, .insertParagraph, .insertLineBreak] {
      removals.append(editor.registerCommand(type: type, listener: { _ in
        MainActor.assumeIsolated { Self.selectionTouchesLocked() }
      }, priority: .Critical))
    }
    removals.append(editor.registerCommand(type: .paste, listener: { [weak editor] payload in
      MainActor.assumeIsolated {
        if Self.selectionTouchesLocked() { return true }
        guard let editor, let board = payload as? UIPasteboard else { return false }
        return Self.pasteWithoutComplexBlocks(board, editor: editor)
      }
    }, priority: .Critical))
  }

  public func remove() {
    removals.forEach { $0() }
    removals = []
  }

  nonisolated static func isLocked(_ node: Node) -> Bool {
    (node as? KeptNode)?.isBlock == true || (node as? OpaqueNode)?.isBlock == true
  }

  // A complex block is written to Loro without its subtree, so a pasted copy would reach other peers empty.
  private static func pasteWithoutComplexBlocks(_ board: UIPasteboard, editor: Editor) -> Bool {
    let items = board.itemSet(withPasteboardTypes: [LexicalConstants.pasteboardIdentifier])
    guard let data = board.data(forPasteboardType: LexicalConstants.pasteboardIdentifier, inItemSet: items)?.last,
      let nodes = (try? JSONDecoder().decode(JSONValue.self, from: data))?.array
    else { return false }
    let kept = withoutComplexBlocks(nodes)
    guard kept != nodes else { return false }
    guard !kept.isEmpty, let filtered = try? JSONEncoder().encode(JSONValue.array(kept)) else { return true }
    let stripped = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: stripped.name) }
    stripped.items = [[LexicalConstants.pasteboardIdentifier: filtered]]
    _ = editor.dispatchCommand(type: .paste, payload: stripped)
    return true
  }

  static func withoutComplexBlocks(_ nodes: [JSONValue]) -> [JSONValue] {
    nodes.compactMap { node in
      guard var fields = node.object, let children = fields["children"]?.array else { return node }
      if let type = fields["type"]?.string, !DocumentSource.native.contains(type), !children.isEmpty { return nil }
      fields["children"] = .array(withoutComplexBlocks(children))
      return .object(fields)
    }
  }

  static func selectionTouchesLocked() -> Bool {
    guard let selection = try? getSelection() else { return false }
    if let nodes = selection as? NodeSelection {
      return (try? nodes.getNodes())?.contains(where: isLocked) ?? false
    }
    guard let range = selection as? RangeSelection, !range.isCollapsed() else { return false }
    return (try? range.getNodes())?.contains(where: isLocked) ?? false
  }
}
