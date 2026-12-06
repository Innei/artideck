import ArtideckKit
import UIKit

final class BoardCommentsSheet: UIViewController, UITableViewDataSource, UITableViewDelegate {
  enum Target: Equatable {
    case thread(String)
    case board(String)
  }

  private let store: ArtboardStore
  private let onShowBoard: (String) -> Void
  private let table = UITableView(frame: .zero, style: .plain)
  private let composer = CommentComposer()
  private var threads: [BoardThread] = []
  private var pins: [String: Int] = [:]
  private var target: Target?

  init(store: ArtboardStore, target: Target?, onShowBoard: @escaping (String) -> Void) {
    self.store = store
    self.target = target
    self.onShowBoard = onShowBoard
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  static func present(_ sheet: BoardCommentsSheet, from host: UIViewController) {
    let navigation = UINavigationController(rootViewController: sheet)
    if let presentation = navigation.sheetPresentationController {
      presentation.detents = [.medium(), .large()]
      presentation.prefersGrabberVisible = true
      presentation.prefersScrollingExpandsWhenScrolledToEdge = false
    }
    host.present(navigation, animated: true)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.title = String(localized: "comments.title")
    navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    table.dataSource = self
    table.delegate = self
    table.separatorStyle = .none
    table.backgroundColor = Palette.background
    table.keyboardDismissMode = .interactive
    table.sectionHeaderTopPadding = 0
    table.accessibilityIdentifier = "artboard.comments"
    table.register(MessageCell.self, forCellReuseIdentifier: MessageCell.reuse)
    table.register(ThreadHeaderView.self, forHeaderFooterViewReuseIdentifier: ThreadHeaderView.reuse)
    composer.onSend = { [weak self] text in self?.send(text) }
    composer.onClear = { [weak self] in self?.retarget(nil) }
    for view in [table, composer] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      self.view.addSubview(view)
    }
    NSLayoutConstraint.activate([
      table.topAnchor.constraint(equalTo: view.topAnchor),
      table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      table.bottomAnchor.constraint(equalTo: composer.topAnchor),
      composer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      composer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
    ])
    refresh()
    if case .board = target { composer.focus() }
  }

  func refresh() {
    let model = store.model
    let all = model.threads.filter { $0.isCommentThread && $0.hasLiveMessage && $0.anchor.page == model.page }
    pins = BoardThread.pinNumbers(model.threads)
    threads = all.filter(\.isOpen) + all.filter { !$0.isOpen }
    if case .thread(let id) = target, !threads.contains(where: { $0.id == id }) { target = nil }
    composer.isHidden = !store.canAct || target == nil
    updateComposer()
    table.backgroundView = threads.isEmpty ? emptyState() : nil
    table.reloadData()
  }

  private func summary(_ thread: BoardThread) -> String {
    let board = thread.anchor.board.flatMap { store.model.canvas.boards[$0]?.title ?? $0 }
      ?? thread.anchor.group.flatMap { store.model.canvas.groups[$0]?.title ?? $0 } ?? ""
    guard let pin = pins[thread.id] else { return board }
    return String(localized: "artboard.comments.pin \(pin) \(board)")
  }

  private func updateComposer() {
    switch target {
    case .thread(let id):
      let thread = threads.first { $0.id == id }
      composer.show(target: thread.map { String(localized: "comments.replyingTo \(summary($0))") }, placeholder: String(localized: "comments.placeholder.reply"), clearable: true)
    case .board(let board):
      let title = store.model.canvas.boards[board]?.title ?? board
      composer.show(target: String(localized: "artboard.comments.on \(title)"), placeholder: String(localized: "comments.placeholder.new"), clearable: true)
    case nil:
      composer.show(target: nil, placeholder: "", clearable: false)
    }
  }

  private func retarget(_ next: Target?) {
    target = next
    composer.isHidden = !store.canAct || next == nil
    updateComposer()
    if next != nil { composer.focus() } else { view.endEditing(true) }
  }

  private func emptyState() -> UIView {
    let label = UILabel()
    label.text = String(localized: "comments.empty")
    label.textColor = Palette.textTertiary
    label.font = .scaled(15)
    label.adjustsFontForContentSizeCategory = true
    label.textAlignment = .center
    return label
  }

  private func send(_ text: String) {
    let op: BoardOp
    switch target {
    case .thread(let id):
      op = .reply(threadId: id, text: text)
    case .board(let board):
      guard let spec = store.model.canvas.boards[board] else { return }
      op = .pin(page: store.model.page, board: board, x: spec.rect.w / 2, y: spec.rect.h / 2, text: text)
    case nil:
      return
    }
    composer.busy = true
    Task {
      let sent = await store.send(op)
      composer.busy = false
      guard sent else { return alert(String(localized: "comments.sendFailed")) }
      composer.reset()
      if case .board = target { target = nil }
      refresh()
    }
  }

  private func alert(_ message: String) {
    let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "OK", style: .default))
    present(alert, animated: true)
  }

  func numberOfSections(in tableView: UITableView) -> Int { threads.count }

  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    threads[section].messages.filter { !$0.deleted }.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: MessageCell.reuse, for: indexPath) as! MessageCell
    let thread = threads[indexPath.section]
    cell.show(thread.messages.filter { !$0.deleted }[indexPath.row])
    cell.contentView.alpha = thread.isOpen ? 1 : 0.55
    return cell
  }

  func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
    let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: ThreadHeaderView.reuse) as! ThreadHeaderView
    let thread = threads[section]
    header.show(summary: summary(thread), resolved: !thread.isOpen)
    header.onTap = thread.anchor.board.map { board in { [weak self] in self?.dismiss(animated: true) { self?.onShowBoard(board) } } }
    return header
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard store.canAct else { return }
    retarget(.thread(threads[indexPath.section].id))
  }

  func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
    guard store.canRemove else { return nil }
    let thread = threads[indexPath.section]
    let message = thread.messages.filter { !$0.deleted }[indexPath.row]
    let delete = UIContextualAction(style: .destructive, title: String(localized: "comments.delete")) { [weak self] _, _, done in
      Task {
        let removed = await self?.store.send(.delete(threadId: thread.id, messageId: message.id)) ?? false
        done(removed)
        self?.refresh()
      }
    }
    return UISwipeActionsConfiguration(actions: [delete])
  }
}
