import ArtideckKit
import UIKit

extension ArtboardViewController {
  func pins(on board: String) -> [(thread: String, number: Int, x: Double, y: Double)] {
    let numbers = BoardThread.pinNumbers(store.model.threads)
    return store.model.threads.compactMap { thread in
      guard thread.anchor.board == board, thread.isCommentThread, thread.isOpen, thread.hasLiveMessage, let number = numbers[thread.id] else { return nil }
      return (thread.id, number, thread.anchor.x, thread.anchor.y)
    }
  }

  func canMark(_ board: String?) -> Bool {
    guard store.canAct, let board, let spec = store.payload.canvas.boards[board] else { return false }
    return !spec.isMedia && pool.existing(board) != nil
  }

  /// Whether 框选 can start on the board shown: a web board the person may comment on, or a web board
  /// of a stacked verify page, which startMarking first opens on its own.
  var markable: Bool {
    guard let board = current else { return false }
    if canMark(board) { return true }
    guard stackedHere, store.canAct, let spec = store.payload.canvas.boards[board] else { return false }
    return !spec.isMedia
  }

  func startMarking() {
    if marking == nil, stackedHere, let board = current, let group = store.model.question(of: board)?.id {
      alone(group, at: board)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.startMarking() }
      return
    }
    guard marking == nil, let board = current, canMark(board), let web = pool.existing(board), let spec = store.payload.canvas.boards[board] else { return }
    pager.setPaging(false)
    bar.isHidden = true
    pageControl.isHidden = true
    swipeHint.isHidden = true
    marking = MarkSession(
      host: view,
      web: web,
      header: pager.cell(for: board)?.header,
      board: board,
      boardSize: CGSize(width: spec.rect.w, height: spec.rect.h),
      page: store.page,
      send: { [weak self] op in
        guard let self else { return false }
        let sent = await store.send(op)
        if !sent { failed() }
        return sent
      },
      ended: { [weak self] in
        guard let self else { return }
        marking = nil
        pager.setPaging(true)
        bar.isHidden = false
        pageControl.isHidden = false
        refresh()
        placeDots()
      }
    )
  }
}
