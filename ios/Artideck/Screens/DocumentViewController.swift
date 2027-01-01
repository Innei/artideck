import ArtideckKit
import UIKit

/// A document, drawn by the web viewer built into the app. The app keeps the bar (outline, share, reconnect),
/// the comments button and sheet, the words of the status line and the saved copies; the page draws everything else.
final class DocumentViewController: UIViewController {
  private var artifact: Artifact
  private let link: ArtifactLink
  /// A document with pages: the tree, and which page this screen shows.
  private var pages: DocumentPages?
  private let page = DocumentWebView()
  private lazy var outlineButton: UIBarButtonItem = {
    let item = UIBarButtonItem(image: UIImage(systemName: "list.bullet"), menu: nil)
    item.accessibilityIdentifier = "document.outline"
    return item
  }()
  private lazy var moreButton: UIBarButtonItem = {
    let item = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: nil)
    item.accessibilityIdentifier = "document.more"
    return item
  }()
  private lazy var comments = CommentsStore(link: link, mode: .document)
  private lazy var commentsButton = CommentsFab { [weak self] in self?.openComments(nil) }
  /// Where the status pill's menu opens: moved onto the pill the page reports tapped.
  private let statusAnchor = UIButton(type: .custom)
  private let follow: (URL, UIViewController) -> Void
  private var headings: [DocumentHeading] = []
  private var labels: [String: String] = [:]
  private var status = LiveStatus.connecting
  private var shown: HostView.Content?
  /// When the live copy kept from last time was saved, while that is what the page shows.
  private var keptAt: Date?
  /// When the page last had the live document: once live, it keeps that copy when the computer goes away.
  private var liveAt: Date?
  private var commentOps: [Int: CheckedContinuation<JSONValue, any Error>] = [:]
  private var nextOp = 1
  private var pushed: CommentsPage?
  private var pageReady = false
  /// The block the link points at (`?block=`), until the page has been asked to show it.
  private var targetBlock: String?

  init(artifact: Artifact, link: ArtifactLink, follow: @escaping (URL, UIViewController) -> Void) {
    self.artifact = artifact
    let pages = DocumentPages(payload: artifact.payload)
    self.pages = pages
    // The page Cloud answered with: the home page when the one asked for is gone.
    self.link = link.onPage(pages?.current)
    self.follow = follow
    targetBlock = link.target["block"]
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func loadView() {
    // The page starts under the navigation bar so nothing of it slides beneath the bar; the bar sits on the app's background.
    let container = UIView()
    container.backgroundColor = Palette.background
    page.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(page)
    statusAnchor.showsMenuAsPrimaryAction = true
    statusAnchor.isAccessibilityElement = false
    container.addSubview(statusAnchor)
    commentsButton.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(commentsButton)
    NSLayoutConstraint.activate([
      commentsButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
      commentsButton.bottomAnchor.constraint(equalTo: container.safeAreaLayoutGuide.bottomAnchor, constant: -12),
      page.topAnchor.constraint(equalTo: container.safeAreaLayoutGuide.topAnchor),
      page.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      page.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      page.bottomAnchor.constraint(equalTo: container.bottomAnchor),
    ])
    view = container
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.title = nil
    navigationItem.largeTitleDisplayMode = .never
    showPages()
    comments.onPage = { [weak self] all in
      guard let self, let pages = self.pages else { return all }
      return all.on(page: pages.current) { _ in false }
    }
    page.onMessage = { [weak self] in self?.handle($0) }
    show()
    outlineButton.preferredMenuElementOrder = .fixed
    refreshOutline()
    navigationItem.rightBarButtonItems = [moreButton, outlineButton]
    refreshMore()
    Task {
      await comments.load()
      setNeedsUpdateProperties()
    }
  }

  func refresh(with fresh: Artifact) {
    let previous = artifact
    artifact = fresh
    let freshPages = DocumentPages(payload: fresh.payload)
    if freshPages != pages, freshPages?.current == pages?.current {
      pages = freshPages
      showPages()
    }
    // A live grant runs out: a fresh live content base reaches the page even while it is live.
    if fresh.liveContentBase != previous.liveContentBase { return show() }
    if fresh.version != previous.version || fresh.updatedAt != previous.updatedAt || fresh.published != previous.published {
      page.send(.header(header()))
    }
    guard !showsLive, fresh.payload?["state"] != previous.payload?["state"] || fresh.contentBase != previous.contentBase else { return }
    show()
  }

  // MARK: What the page shows

  private var isLive: Bool { artifact.liveContentBase != nil && AppSession.shared.account != nil }

  private var showsLive: Bool {
    switch status {
    case .editing, .readOnly: true
    default: false
    }
  }

  private func show() {
    // What the page shows is settled first: the status line above the title names it.
    let content = content()
    shown = content
    let view = hostView(content)
    page.load(view, contentHosts: Set([artifact.contentBase, artifact.liveContentBase].compactMap { $0?.host() }))
    explainUnpublished(status)
  }

  private func hostView(_ content: HostView.Content) -> HostView {
    let published = artifact.contentBase.flatMap(DocumentAsset.hostBase(for:))
    let live = artifact.liveContentBase.flatMap(DocumentAsset.hostBase(for:))
    let base = published ?? live ?? DocumentAsset.page
    return HostView(
      id: link.id,
      page: link.page,
      contentBase: base,
      content: content,
      comments: comments.page?.file,
      live: isLive ? HostView.Live(url: Relay.viewerURL(for: link), contentBase: live ?? base) : nil,
      pages: pages.map { _ in HostView.Pages(origin: Cloud.origin, tree: artifact.payload?["pages"]?["tree"] ?? .array([])) },
      header: header()
    )
  }

  private func content() -> HostView.Content {
    let saved = AppSession.shared.account.flatMap { ArtifactCache.shared?.liveDocument(link.cacheKey, account: $0.login) }
    let content = HostView.Content.choose(live: isLive, saved: saved, publishedAt: ArtifactMeta.date(artifact.updatedAt), state: artifact.payload?["state"])
    if case .kept = content { keptAt = saved?.savedAt } else { keptAt = nil }
    return content
  }

  /// The line above the title; only a document that can come live has a status pill.
  private func header() -> HostHeader {
    DocumentHeaderText.header(for: artifact, status: isLive ? DocumentStatusLine.of(status, showing: showing) : nil)
  }

  private var showing: DocumentStatusLine.Showing {
    if let liveAt { return .kept(liveAt) }
    switch shown {
    case .published: return .published
    case .kept: return .kept(keptAt ?? .now)
    case .waiting, nil: return .nothing
    }
  }

  // MARK: The bridge

  private func handle(_ message: PageMessage) {
    switch message {
    case .ready:
      if pageReady {
        failCommentOps()
        page.send(.header(header()))
      }
      pageReady = true
      if let targetBlock { page.send(.focus(blockId: targetBlock)) }
    case .state(let lineage, let snapshot):
      liveAt = .now
      guard let login = AppSession.shared.account?.login, let data = Data(base64Encoded: snapshot) else { return }
      ArtifactCache.shared?.saveLive(lineage: lineage, snapshot: data, for: link.cacheKey, account: login)
    case .comments(let file):
      if let live = CommentsPage.live(file) { comments.received(live) }
    case .threads(let list):
      labels = Dictionary(list.map { ($0.id, $0.label) }, uniquingKeysWith: { $1 })
    case .comment(let anchor):
      openComments(.anchor(anchor))
    case .openThread(let id):
      openComments(.thread(id))
    case .openList:
      openComments(nil)
    case .openURL(let url):
      open(url)
    case .outline(let items):
      headings = items
      refreshOutline()
      showTargetBlock()
    case .liveStatus(let live):
      showStatus(live)
    case .statusTap(let rect):
      showStatusMenu(at: rect)
    case .needTicket(let rid):
      Task {
        do {
          let ticket = try await AppSession.shared.client.relayTicket(for: link.id)
          page.send(.reply(rid: rid, .success(.string(ticket))))
        } catch {
          page.send(.reply(rid: rid, .failure(.init(String(describing: error)))))
        }
      }
    case .fetch(let rid, let path, let method, let body):
      guard DocumentFetch.allowed(path: path, method: method, document: link.id), let body else {
        return page.send(.reply(rid: rid, .failure("refused")))
      }
      Task {
        do {
          try await AppSession.shared.client.postCommentBody(Data(body.utf8), on: link)
          page.send(.reply(rid: rid, .success(.null)))
          await comments.load()
        } catch {
          page.send(.reply(rid: rid, .failure(.init(String(describing: error)))))
        }
      }
    case .reply(let rid, let ok, let data, let error):
      guard let waiter = commentOps.removeValue(forKey: rid) else { return }
      if ok { waiter.resume(returning: data ?? .null) } else { waiter.resume(throwing: PageError(message: error ?? "failed")) }
    }
  }

  /// The page has drawn the document once it sends its outline: the block the link points at can be found now.
  private func showTargetBlock() {
    guard let block = targetBlock else { return }
    targetBlock = nil
    page.send(.focus(blockId: block))
  }

  private struct PageError: Error {
    let message: String
  }

  /// A comment op from the sheet, made by the page over its relay socket; answers like the hub does.
  private func sendCommentOp(_ op: JSONValue) async throws -> JSONValue {
    let rid = nextOp
    nextOp += 1
    let file = try await withCheckedThrowingContinuation { continuation in
      commentOps[rid] = continuation
      page.send(.commentOp(rid: rid, op: op["comment"] ?? op))
    }
    return ["comments": file]
  }

  private func failCommentOps() {
    let waiting = commentOps
    commentOps = [:]
    waiting.values.forEach { $0.resume(throwing: PageError(message: "reloaded")) }
  }

  private func showStatus(_ live: LiveHostStatus) {
    status = live.liveStatus
    if case .editing = status { liveAt = .now }
    refreshMore()
    page.send(.header(header()))
    if live.online, !comments.isLive {
      comments.goLive { [weak self] op in
        guard let self else { throw PageError(message: "gone") }
        return try await self.sendCommentOp(op)
      }
    } else if !live.online, comments.isLive {
      Task { await comments.leaveLive() }
    }
    explainUnpublished(status)
  }

  /// The bar keeps the outline and the artifact menu (with Reconnect while the computer can be dialed again);
  /// the status is on the page, above the title, and comments open from the round button over it.
  private func refreshMore() {
    var menu = ArtifactMenu.make(link: link) { [weak self] in self?.share() }
    if let reconnect = reconnectAction() { menu = UIMenu(options: .displayInline, children: [reconnect] + menu.children) }
    moreButton.menu = menu
  }

  private func reconnectAction() -> UIAction? {
    guard isLive, LiveCapsule.canReconnect(status) else { return nil }
    return UIAction(title: String(localized: "live.reconnect"), image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
      self?.page.send(.reconnect)
    }
  }

  /// The pill's menu says what the status means, and offers Reconnect when it can help.
  private func showStatusMenu(at rect: CGRect) {
    let detail = LiveCapsule.detail(status, published: artifact.published)
    let actions = reconnectAction().map { [$0] } ?? []
    guard detail != nil || !actions.isEmpty else { return }
    statusAnchor.frame = page.convert(rect, to: view)
    statusAnchor.menu = UIMenu(title: detail ?? "", children: actions)
    statusAnchor.performPrimaryAction()
  }

  private func explainUnpublished(_ status: LiveStatus) {
    // Nothing to comment on while a notice takes the page's place.
    defer { commentsButton.isHidden = contentUnavailableConfiguration != nil }
    if let shown, shown.asksForSignIn(signedIn: AppSession.shared.account != nil) { return askToSignIn() }
    guard let shown, shown.coversPage(status) else {
      if case .connecting = status, shown == .waiting { return }
      return contentUnavailableConfiguration = nil
    }
    switch status {
    case .offline, .refused, .readOnly:
      var config = UIContentUnavailableConfiguration.empty()
      config.image = UIImage(systemName: "desktopcomputer")
      config.text = String(localized: "document.unpublished.title")
      config.secondaryText = status == .offline
        ? String(localized: "document.unpublished.offline")
        : String(localized: "document.unpublished.unavailable")
      var button = UIButton.Configuration.filled()
      button.title = String(localized: "access.retry")
      button.baseBackgroundColor = Palette.text
      button.baseForegroundColor = Palette.background
      button.cornerStyle = .capsule
      config.button = button
      config.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.page.send(.reconnect) }
      contentUnavailableConfiguration = config
    case .editing:
      contentUnavailableConfiguration = nil
    case .connecting:
      break
    }
  }

  /// Signed out, a document that is not published can only come live, and live needs the account.
  private func askToSignIn(busy: Bool = false) {
    defer { commentsButton.isHidden = true }
    var config = UIContentUnavailableConfiguration.empty()
    config.image = UIImage(systemName: "lock")
    config.text = String(localized: "access.signIn.title")
    config.secondaryText = String(localized: "access.signIn.body")
    var button = UIButton.Configuration.filled()
    button.title = String(localized: "access.signIn.continue")
    button.baseBackgroundColor = Palette.text
    button.baseForegroundColor = Palette.background
    button.cornerStyle = .capsule
    button.showsActivityIndicator = busy
    config.button = button
    config.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.signIn() }
    contentUnavailableConfiguration = config
  }

  private func signIn() {
    guard let window = view.window else { return }
    askToSignIn(busy: true)
    Task {
      do {
        try await AppSession.shared.signIn(from: window)
        reopen()
      } catch {
        askToSignIn()
      }
    }
  }

  /// Opens this link again, as a tap on it would, so the signed-in account loads it.
  private func reopen() {
    guard let stack = navigationController?.viewControllers, let index = stack.firstIndex(of: self), index > 0 else { return }
    follow(link.webURL, stack[index - 1])
  }

  // MARK: Pages, links and the bar

  private func showPages() {
    navigationItem.titleView = pages.map { PageSwitcher(pages: $0) { [weak self] in self?.open(page: $0) } }
  }

  /// Another page of this document takes this screen's place, as a link to it would.
  private func open(page: String) {
    guard page != pages?.current, let stack = navigationController?.viewControllers,
      let index = stack.firstIndex(of: self), index > 0
    else { return }
    follow(link.onPage(page).webURL, stack[index - 1])
  }

  private func open(_ url: URL) {
    if let target = ArtifactLink(url: url), target.id == link.id, pages != nil {
      return open(page: target.page ?? DocumentPages.home)
    }
    follow(url, self)
  }

  override func updateProperties() {
    super.updateProperties()
    // The page draws the marks; while live it has the threads from the hub already.
    commentsButton.show(count: comments.openCount)
    if let current = comments.page, !comments.isLive, current != pushed {
      pushed = current
      page.send(.comments(current.file))
    }
  }

  private func refreshOutline() {
    outlineButton.menu = outlineMenu()
    outlineButton.isEnabled = !headings.isEmpty
  }

  private func outlineMenu() -> UIMenu {
    var items = headings
    if items.filter({ $0.level == 1 }).count == 1, items.first?.level == 1 { items.removeFirst() }
    let top = items.map(\.level).min() ?? 1
    var sections: [[DocumentHeading]] = []
    for item in items {
      if item.level == top || sections.isEmpty { sections.append([item]) } else { sections[sections.count - 1].append(item) }
    }
    return UIMenu(title: String(localized: "document.outline"), children: sections.map { section in
      UIMenu(options: .displayInline, children: section.map { item in
        UIAction(title: item.text) { [weak self] _ in self?.page.send(.focus(blockId: item.id)) }
      })
    })
  }

  private func openComments(_ target: CommentsSheet.Target?) {
    if presentedViewController != nil { dismiss(animated: false) }
    let sheet = CommentsSheet(store: comments, target: target, summary: { [weak self] thread in
      self?.summary(of: thread) ?? ""
    }, onShowBlock: { [weak self] thread in self?.showThread(thread) })
    CommentsSheet.present(sheet, from: self)
    if case .thread(let id) = target, let thread = comments.page?.comments.first(where: { $0.id == id }) { showThread(thread) }
  }

  /// The page lights the thread's mark and brings it above the sheet, which stays open.
  private func showThread(_ thread: CommentThread) {
    guard let block = thread.blockId else { return }
    page.send(.focus(blockId: block, threadId: thread.id))
  }

  private func summary(of thread: CommentThread) -> String {
    if let ask = thread.ask { return String(localized: "comments.answer \(ask)") }
    if !thread.quote.isEmpty { return thread.quote }
    let label = labels[thread.id] ?? ""
    return label.isEmpty ? String(localized: "comments.wholeBlock") : label
  }

  private func share() {
    let sheet = UIActivityViewController(activityItems: [link.webURL], applicationActivities: nil)
    sheet.popoverPresentationController?.sourceItem = moreButton
    present(sheet, animated: true)
  }
}
