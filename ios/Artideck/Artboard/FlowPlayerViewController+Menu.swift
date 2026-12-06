import ArtideckKit
import UIKit

extension FlowPlayerViewController {
  func menuItems() -> [UIMenuElement] {
    guard let host else { return [] }
    var walking: [UIMenuElement] = [
      UIAction(title: String(localized: "artboard.flow.restart"), image: UIImage(systemName: "arrow.counterclockwise")) { [weak self] _ in
        guard let self else { return }
        restart(at: start)
      }.identified("artboard.flow.restart"),
    ]
    walking.append(UIAction(title: String(localized: "artboard.flow.map"), image: UIImage(systemName: "list.bullet.indent")) { [weak self] _ in self?.showMap() }.identified("artboard.flow.showMap"))
    let starts = flow.starts
    if starts.count > 1 {
      walking.append(UIMenu(title: String(localized: "artboard.flow.starts"), image: UIImage(systemName: "flag"), children: starts.map { board in
        UIAction(title: title(of: board), state: board == start ? .on : .off) { [weak self] _ in self?.restart(at: board) }.identified("artboard.flow.start.\(board)")
      }))
    }
    var board: [UIMenuElement] = [
      UIAction(title: String(localized: "comments.title"), image: UIImage(systemName: "bubble.left")) { [weak host] _ in host?.showComments(nil) }.identified("artboard.flow.comments"),
    ]
    if host.canMark(current) {
      board.append(UIAction(title: String(localized: "artboard.mark.action"), image: UIImage(systemName: "viewfinder")) { [weak self] _ in self?.startMarking() }.identified("artboard.mark.action"))
    }
    if host.declarations[current]?.schema != nil {
      board.append(UIAction(title: String(localized: "artboard.tweaks"), image: UIImage(systemName: "slider.horizontal.3")) { [weak host] _ in host?.showTweaks() }.identified("artboard.flow.tweaks"))
    }
    board.append(UIAction(title: String(localized: "artboard.overview"), image: UIImage(systemName: "square.grid.2x2")) { [weak host] _ in host?.showCanvas() }.identified("artboard.flow.canvas"))
    board.append(UIAction(title: String(localized: "artboard.flow.pager"), image: UIImage(systemName: "rectangle.split.3x1")) { [weak self] _ in
      guard let self else { return }
      host.leavePlayer(showing: current)
    }.identified("artboard.flow.pager"))
    return [
      UIMenu(options: .displayInline, children: walking),
      UIMenu(options: .displayInline, children: board),
      UIMenu(options: .displayInline, children: host.moreMenu().children),
    ]
  }

  func showMap() {
    let sheet = FlowMapSheet(rows: flow.outline(from: start), current: current, visited: walk.visited, title: { [weak self] node in self?.title(of: node) ?? node }) { [weak self] board in self?.jump(to: board) }
    FlowMapSheet.present(sheet, from: self)
  }

  func startMarking() {
    guard marking == nil, let host, host.canMark(current), let web = host.pool.existing(current), let spec = store.payload.canvas.boards[current] else { return }
    dock.isHidden = true
    marking = MarkSession(
      host: view,
      web: web,
      header: nil,
      board: current,
      boardSize: CGSize(width: spec.rect.w, height: spec.rect.h),
      page: store.page,
      send: { [weak host] op in
        guard let host else { return false }
        let sent = await host.store.send(op)
        if !sent { host.failed() }
        return sent
      },
      ended: { [weak self] in
        guard let self else { return }
        marking = nil
        dock.isHidden = false
        storeChanged()
      }
    )
  }
}
