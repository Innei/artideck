import ArtideckKit
import Foundation
import Lexical
import UIKit

@MainActor
final class BlockState {
  private static var registry: [ObjectIdentifier: BlockState] = [:]

  private weak var editor: Editor?
  var heights: [NodeKey: CGFloat] = [:]
  var expanded: [NodeKey: Bool] = [:]
  var tables: [NodeKey: (width: CGFloat, source: JSONValue, layout: TableLayout, cells: [[TableCell]])] = [:]
  var openURL: ((URL) -> Void)?
  var asks: [String: AskTagLook] = [:]
  var refs: [String: RefInfo] = [:]
  var tableModes: [NodeKey: Bool] = [:]
  weak var askPresenter: AskPresenter?
  var page: BlockPage?
  var editing = false

  init(editor: Editor) {
    self.editor = editor
    Self.registry = Self.registry.filter { $0.value.editor != nil }
    Self.registry[ObjectIdentifier(editor)] = self
  }

  static func of(_ editor: Editor) -> BlockState? {
    guard let state = registry[ObjectIdentifier(editor)], state.editor === editor else { return nil }
    return state
  }

  func setHeight(_ height: CGFloat, for key: NodeKey) {
    let rounded = ceil(height)
    guard heights[key] != rounded else { return }
    heights[key] = rounded
    relayout(key)
  }

  func toggle(_ key: NodeKey, initially open: Bool) {
    expanded[key] = !(expanded[key] ?? open)
    relayout(key)
  }

  func isExpanded(_ key: NodeKey, initially open: Bool) -> Bool {
    expanded[key] ?? open
  }

  func showsTable(_ key: NodeKey) -> Bool {
    tableModes[key] ?? false
  }

  func setShowsTable(_ table: Bool, for key: NodeKey) {
    guard showsTable(key) != table else { return }
    tableModes[key] = table
    relayout(key)
  }

  func relayoutLocked() {
    try? editor?.update {
      for node in getRoot()?.getChildren() ?? [] where EditLock.isLocked(node) {
        _ = try node.getWritable()
      }
    }
  }

  private func relayout(_ key: NodeKey) {
    try? editor?.update {
      _ = try getNodeByKey(key: key)?.getWritable()
    }
  }
}
