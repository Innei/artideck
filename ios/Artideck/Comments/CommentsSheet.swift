import ArtideckKit
import UIKit

final class CommentsSheet: UIViewController, UITableViewDataSource, UITableViewDelegate {
  enum Target: Equatable {
    case thread(String)
    case block(blockId: String, quote: String)
    /// A new thread on the anchor the document page gave, kept whole.
    case anchor(JSONValue)

    var newBlock: String? {
      switch self {
      case .block(let blockId, _): blockId
      case .anchor(let anchor): anchor["blockId"]?.string
      case .thread: nil
      }
    }
  }

  private let store: CommentsStore
  private let summary: (CommentThread) -> String
  private let onShowBlock: ((CommentThread) -> Void)?
  private let table = UITableView(frame: .zero, style: .plain)
  private let composer = CommentComposer()
  private let notice = UIButton(type: .system)
  private var threads: [CommentThread] = []
  private var target: Target?

  init(store: CommentsStore, target: Target? = nil, summary: @escaping (CommentThread) -> String, onShowBlock: ((CommentThread) -> Void)? = nil) {
    self.store = store
    self.target = target
    self.summary = summary
    self.onShowBlock = onShowBlock
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  static func present(_ sheet: CommentsSheet, from host: UIViewController) {
    let navigation = UINavigationController(rootViewController: sheet)
    if let presentation = navigation.sheetPresentationController {
      presentation.detents = [.medium(), .large()]
      presentation.prefersGrabberVisible = true
      presentation.prefersScrollingExpandsWhenScrolledToEdge = false
      // Half height, over a page that stays lit and scrolls: a thread tapped here is shown above the sheet.
      presentation.largestUndimmedDetentIdentifier = .medium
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
    table.register(MessageCell.self, forCellReuseIdentifier: MessageCell.reuse)
    table.register(ThreadHeaderView.self, forHeaderFooterViewReuseIdentifier: ThreadHeaderView.reuse)
    var noticeConfig = UIButton.Configuration.plain()
    noticeConfig.baseForegroundColor = Palette.textSecondary
    noticeConfig.titleAlignment = .center
    noticeConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var attributes = attributes
      attributes.font = .scaled(13)
      return attributes
    }
    notice.configuration = noticeConfig
    notice.followsTextSize()
    notice.addAction(UIAction { [weak self] _ in self?.signIn() }, for: .primaryActionTriggered)
    composer.onSend = { [weak self] text in self?.send(text) }
    composer.onClear = { [weak self] in self?.retarget(nil) }
    for view in [table, composer, notice] as [UIView] {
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
      notice.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
      notice.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
      notice.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      notice.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8),
    ])
    refresh()
    Task {
      await store.load()
      refresh()
      if target?.newBlock != nil { composer.focus() }
    }
  }

  override func updateProperties() {
    super.updateProperties()
    refresh()
  }

  private func refresh() {
    let order = (store.page?.comments ?? []).filter { !$0.visibleMessages.isEmpty }
    threads = order.filter { !$0.resolved } + order.filter(\.resolved)
    let open = store.openCount
    navigationItem.subtitle = threads.isEmpty ? nil
      : [String(localized: "comments.threads \(threads.count)"), open > 0 ? String(localized: "comments.open \(open)") : nil].compactMap(\.self).joined(separator: " · ")
    if case .thread(let id) = target, !threads.contains(where: { $0.id == id }) { target = nil }
    composer.isHidden = !store.canWrite || target == nil
    notice.isHidden = !composer.isHidden || store.page == nil
    let signedOut = store.page?.signedIn == false
    notice.configuration?.title = String(localized: signedOut ? "comments.signIn" : store.mode == .readOnly ? "comments.readOnly" : "comments.pickBlock")
    notice.isUserInteractionEnabled = signedOut
    // The hint sits over the list's end: the last thread scrolls clear of it.
    table.contentInset.bottom = notice.isHidden ? 0 : 44
    updateComposer()
    table.backgroundView = threads.isEmpty ? emptyState() : nil
    table.reloadData()
  }

  private func updateComposer() {
    switch target {
    case .thread(let id):
      let thread = threads.first { $0.id == id }
      composer.show(target: thread.map { String(localized: "comments.replyingTo \(summary($0))") }, placeholder: String(localized: "comments.placeholder.reply"), clearable: true)
    case .block(_, let quote):
      composer.show(target: String(localized: "comments.newOn \(quote.isEmpty ? String(localized: "comments.wholeBlock") : quote)"), placeholder: String(localized: "comments.placeholder.new"), clearable: true)
    case .anchor(let anchor):
      let quote = anchor["quote"]?.string ?? ""
      composer.show(target: String(localized: "comments.newOn \(quote.isEmpty ? String(localized: "comments.wholeBlock") : quote)"), placeholder: String(localized: "comments.placeholder.new"), clearable: true)
    case nil:
      composer.show(target: nil, placeholder: "", clearable: false)
    }
  }

  private func retarget(_ next: Target?, focus: Bool = true) {
    let changed = next != target
    target = next
    composer.isHidden = !store.canWrite || next == nil
    notice.isHidden = !composer.isHidden || store.page == nil
    updateComposer()
    if next == nil { view.endEditing(true) } else if focus { composer.focus() }
    if changed { table.reloadData() }
  }

  /// A thread tapped in the list: the page shows its passage above the sheet, and the sheet stays.
  private func select(_ thread: CommentThread) {
    onShowBlock?(thread)
    retarget(.thread(thread.id), focus: false)
  }

  private func isSelected(_ thread: CommentThread) -> Bool { target == .thread(thread.id) }

  private func emptyState() -> UIView {
    let label = UILabel()
    label.text = String(localized: store.failed ? "comments.failed" : "comments.empty")
    label.textColor = Palette.textTertiary
    label.font = .scaled(15)
    label.adjustsFontForContentSizeCategory = true
    label.textAlignment = .center
    return label
  }

  private func send(_ text: String) {
    let post: CommentPost
    switch target {
    case .thread(let id): post = .reply(threadId: id, text: text)
    case .block(let blockId, let quote): post = .create(blockId: blockId, quote: quote, text: text)
    case .anchor(let anchor): post = .createAt(anchor: anchor, text: text)
    case nil: return
    }
    composer.busy = true
    let known = Set(store.page?.threads.map(\.id) ?? [])
    Task {
      let sent = await store.post(post)
      composer.busy = false
      guard sent else { return alert(String(localized: "comments.sendFailed")) }
      composer.reset()
      if let blockId = target?.newBlock {
        target = store.page?.thread(addedSince: known, on: blockId).map { .thread($0.id) }
      }
      refresh()
      reveal(target)
    }
  }

  private func reveal(_ target: Target?) {
    guard case .thread(let id) = target, let section = threads.firstIndex(where: { $0.id == id }) else { return }
    let rows = table.numberOfRows(inSection: section)
    guard rows > 0 else { return }
    table.scrollToRow(at: IndexPath(row: rows - 1, section: section), at: .bottom, animated: true)
  }

  private func signIn() {
    guard let window = view.window else { return }
    Task {
      try? await AppSession.shared.signIn(from: window)
      await store.load()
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
    threads[section].visibleMessages.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: MessageCell.reuse, for: indexPath) as! MessageCell
    cell.show(threads[indexPath.section].visibleMessages[indexPath.row])
    cell.contentView.alpha = threads[indexPath.section].resolved ? 0.55 : 1
    cell.backgroundColor = isSelected(threads[indexPath.section]) ? Palette.accent.withAlphaComponent(0.06) : Palette.background
    return cell
  }

  func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
    let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: ThreadHeaderView.reuse) as! ThreadHeaderView
    let thread = threads[section]
    header.show(summary: summary(thread), resolved: thread.resolved, selected: isSelected(thread))
    header.onTap = onShowBlock == nil ? nil : { [weak self] in self?.select(thread) }
    return header
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    select(threads[indexPath.section])
  }

  func tableView(_ tableView: UITableView, leadingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
    guard store.canResolve else { return nil }
    let thread = threads[indexPath.section]
    let title = String(localized: thread.resolved ? "comments.reopen" : "comments.resolve")
    let action = UIContextualAction(style: .normal, title: title) { [weak self] _, _, done in
      Task {
        let changed = await self?.store.setResolved(!thread.resolved, threadId: thread.id) ?? false
        done(changed)
        if !changed { self?.alert(String(localized: "comments.sendFailed")) }
        self?.refresh()
      }
    }
    action.image = UIImage(systemName: thread.resolved ? "arrow.uturn.backward" : "checkmark")
    action.backgroundColor = thread.resolved ? Palette.textSecondary : Palette.accent
    return UISwipeActionsConfiguration(actions: [action])
  }

  func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
    guard store.page?.canRemove == true else { return nil }
    let thread = threads[indexPath.section]
    let message = thread.visibleMessages[indexPath.row]
    let delete = UIContextualAction(style: .destructive, title: String(localized: "comments.delete")) { [weak self] _, _, done in
      Task {
        let removed = await self?.store.remove(threadId: thread.id, messageId: message.id) ?? false
        done(removed)
        self?.refresh()
      }
    }
    return UISwipeActionsConfiguration(actions: [delete])
  }
}
