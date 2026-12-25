import ArtideckKit
import UIKit

/// A verify group on one page: its boards stacked, and switching between that and one board at a time.
extension ArtboardViewController {
  func configureStack(_ cell: BoardStackCell, _ page: PagerPage) {
    guard player == nil else { return }
    cell.show(boards: page.boards)
    cell.accessibilityIdentifier = "artboard.page.\(page.question)"
    cell.onAlone = { [weak self] board in self?.alone(page.question, at: board) }
    cell.note.text = store.model.bar(at: page.board).provenance?.from.map { String(localized: "artboard.from \($0)") }
    pool.capacity = max(pool.capacity, pager.visibleBoards.count)
    for board in page.boards {
      guard let spec = store.payload.canvas.boards[board], let slot = cell.slot(for: board) else { continue }
      slot.header.text = spec.title ?? board
      if let staged = stage(board, spec: spec) { cell.place(staged, on: board) }
    }
  }

  /// Whether the page shown holds a whole verify group.
  var stackedHere: Bool {
    guard let current, let page = pager.pages.first(where: { $0.boards.contains(current) }) else { return false }
    return page.boards.count > 1
  }

  /// One board of a stacked group on its own page, with full-screen zoom and marking.
  func alone(_ group: String, at board: String) {
    expanded.insert(group)
    current = board
    rebuild(focus: nil)
  }

  func together(_ group: String, at board: String) {
    expanded.remove(group)
    current = board
    rebuild(focus: nil)
  }
}
