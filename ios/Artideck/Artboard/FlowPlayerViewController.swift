import ArtideckKit
import UIKit

final class FlowPlayerViewController: UIViewController {
  weak var host: ArtboardViewController?
  let store: ArtboardStore
  private(set) var flow: ArtboardFlow
  private(set) var walk: FlowWalk
  var start: String
  let dock = FlowDock()
  var marking: MarkSession?
  private let holder = BoardClip(radius: 0, card: .black, screen: .black)
  private let capsule = UIButton(configuration: .glass())
  private var web: BoardWebView?
  private var media: MediaBoardView?
  private var offered: Set<String> = []
  private var hotspots: Set<String> = []
  private var thumbnails: [String: UIImage] = [:]
  private var fade: DispatchWorkItem?
  private var cover: (view: UIView, forward: Bool)?
  private var coverTimeout: DispatchWorkItem?
  private let spinner = UIActivityIndicatorView(style: .medium)

  init(host: ArtboardViewController, store: ArtboardStore, flow: ArtboardFlow, start: String) {
    self.host = host
    self.store = store
    self.flow = flow
    self.start = start
    walk = FlowWalk(start: start)
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  var current: String { walk.current }

  override func loadView() {
    let stage = FlowStage()
    stage.onTouch = { [weak self] in self?.reveal() }
    view = stage
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    view.accessibilityIdentifier = "artboard.flow"
    holder.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tappedMedia(_:))))
    view.addSubview(holder)
    spinner.color = .white
    spinner.hidesWhenStopped = true
    view.addSubview(spinner)
    capsule.configuration?.cornerStyle = .capsule
    capsule.configuration?.baseForegroundColor = Palette.text
    capsule.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(14, .medium)
      return next
    }
    capsule.maximumContentSizeCategory = TypeRange.chrome
    capsule.followsTextSize()
    capsule.addAction(UIAction { [weak self] _ in self?.tappedCapsule() }, for: .primaryActionTriggered)
    dock.onBack = { [weak self] in self?.goBack() }
    dock.onNext = { [weak self] in self?.tappedNext() }
    dock.more.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in completion(self?.menuItems() ?? []) }])
    for chrome in [capsule, dock] as [UIView] {
      chrome.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(chrome)
    }
    NSLayoutConstraint.activate([
      capsule.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
      capsule.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      capsule.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
      dock.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
      dock.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      dock.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -4),
    ])
    let edge = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(swipedBack(_:)))
    edge.edges = .left
    view.addGestureRecognizer(edge)
    show(walk.current, forward: nil)
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    placeBoard()
  }

  func stop() {
    dropCover()
    web?.stopPlaying()
    fade?.cancel()
  }

  func restart(at board: String) {
    start = board
    keepThumbnail()
    walk.restart(at: board)
    show(board, forward: false)
  }

  func jump(to board: String) {
    guard board != walk.current else { return }
    guard flow.isFlowBoard(board) else {
      host?.leavePlayer(showing: board)
      return
    }
    keepThumbnail()
    walk.go(to: board)
    show(board, forward: true)
  }

  func storeChanged() {
    let next = ArtboardFlow(canvas: store.payload.canvas, page: store.page)
    guard next.hasFlow else {
      host?.leavePlayer(showing: nil)
      return
    }
    flow = next
    guard flow.isFlowBoard(walk.current), let first = flow.start(focus: nil) else {
      guard let first = flow.start(focus: store.payload.canvas.focus) else { return }
      start = first
      walk.restart(at: first)
      show(first, forward: nil)
      announce(String(localized: "artboard.flow.changed"))
      return
    }
    if !flow.isFlowBoard(start) { start = first }
    show(walk.current, forward: nil)
  }

  func title(of node: String) -> String {
    if let board = store.payload.canvas.boards[node] { return board.title ?? node }
    return store.payload.canvas.notes[node]?.text ?? node
  }

  func openComments(on board: String) -> Int {
    store.model.threads.filter { $0.anchor.board == board && $0.isCommentThread && $0.isOpen && $0.hasLiveMessage }.count
  }

  private func show(_ board: String, forward: Bool?) {
    guard let host, let spec = store.payload.canvas.boards[board],
      let url = BoardSource.url(contentBase: store.contentBase, board: spec, version: store.payload.versions[spec.file] ?? 0, runtimeVersion: store.payload.runtimeVersion)
    else { return }
    let edges = flow.hotspotEdges(for: board)
    let same = web?.boardId == board && web?.address == url && edges == offered
    host.current = board
    holder.accessibilityIdentifier = "artboard.flow.board.\(board)"
    if !same {
      holder.accessibilityValue = nil
      let snapshot = forward == nil ? nil : holder.snapshotView(afterScreenUpdates: false)
      snapshot?.frame = holder.frame
      let warm = spec.isMedia || host.pool.existing(board)?.address == url
      dropCover()
      if !warm { spinner.startAnimating() }
      web?.endZoom()
      media?.endZoom()
      if let previous = web, previous.boardId != board { previous.stopPlaying() }
      web = nil
      media?.removeFromSuperview()
      media = nil
      hotspots = []
      offered = edges
      if spec.isMedia {
        let view = MediaBoardView()
        view.show(spec, url: url)
        view.onZoom = { [weak self] on in self?.zoomed(on) }
        holder.show(view)
        media = view
      } else {
        let view = host.pool.view(for: board, keeping: [board])
        view.show(boardId: board, board: spec, url: url, runtimeVersion: store.payload.runtimeVersion)
        view.onEvent = { [weak self] event in self?.received(event, from: board) }
        view.onZoom = { [weak self] on in self?.zoomed(on) }
        view.onPin = { [weak self] thread in self?.host?.showComments(.thread(thread)) }
        holder.show(view)
        view.play(edges: edges)
        web = view
      }
      placeBoard()
      if let snapshot, let forward {
        if warm { slide(snapshot, forward: forward) } else { hold(snapshot, forward: forward) }
      }
    }
    web?.showPins(host.pins(on: board))
    update()
    if !same { reveal() }
  }

  private func hold(_ snapshot: UIView, forward: Bool) {
    view.insertSubview(snapshot, aboveSubview: holder)
    cover = (snapshot, forward)
    let timeout = DispatchWorkItem { [weak self] in self?.revealCover() }
    coverTimeout = timeout
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: timeout)
  }

  private func revealCover() {
    coverTimeout?.cancel()
    guard let cover else { return }
    self.cover = nil
    slide(cover.view, forward: cover.forward)
  }

  private func dropCover() {
    coverTimeout?.cancel()
    cover?.view.removeFromSuperview()
    cover = nil
  }

  private func slide(_ snapshot: UIView, forward: Bool) {
    if snapshot.superview == nil { view.insertSubview(snapshot, aboveSubview: holder) }
    holder.transform = CGAffineTransform(translationX: forward ? 60 : -60, y: 0)
    holder.alpha = 0
    UIView.animate(withDuration: 0.28, delay: 0, options: .curveEaseOut) {
      snapshot.transform = CGAffineTransform(translationX: forward ? -60 : 60, y: 0)
      snapshot.alpha = 0
      self.holder.transform = .identity
      self.holder.alpha = 1
    } completion: { _ in snapshot.removeFromSuperview() }
  }

  private func placeBoard() {
    guard let spec = store.payload.canvas.boards[walk.current], spec.rect.w > 0, spec.rect.h > 0 else { return }
    let bounds = view.bounds
    let size = CGSize(width: spec.rect.w, height: spec.rect.h)
    var card = bounds
    if size.width > size.height || bounds.width > bounds.height {
      let scale = min(bounds.width / size.width, bounds.height / size.height)
      let fitted = CGSize(width: size.width * scale, height: size.height * scale)
      card = CGRect(x: (bounds.width - fitted.width) / 2, y: (bounds.height - fitted.height) / 2, width: fitted.width, height: fitted.height)
    }
    holder.place(screen: bounds, card: card, boardSize: size, covered: view.window?.safeAreaInsets ?? view.safeAreaInsets)
    spinner.center = CGPoint(x: card.midX, y: card.midY)
  }

  private func zoomed(_ on: Bool) {
    fade?.cancel()
    UIView.animate(withDuration: 0.2, delay: 0, options: .beginFromCurrentState) { [self] in
      dock.alpha = on ? 0 : 1
      if on { capsule.alpha = 0 }
    }
    if !on { reveal() }
  }

  private func update() {
    let exits = flow.exits(from: walk.current)
    if exits.isEmpty {
      capsule.configuration?.title = String(localized: "artboard.flow.end")
      capsule.accessibilityIdentifier = "artboard.flow.end"
    } else {
      capsule.configuration?.title = String(localized: "artboard.flow.step \(walk.step) \(title(of: walk.current))")
      capsule.accessibilityIdentifier = "artboard.flow.capsule"
    }
    let open = untaken
    let next: String? = switch open.count {
    case 0: nil
    case 1: open[0].label ?? title(of: open[0].target)
    default: String(localized: "artboard.flow.choose")
    }
    dock.show(next: marking == nil ? next : nil, comments: openComments(on: walk.current))
  }

  private var untaken: [FlowExit] {
    flow.exits(from: walk.current).filter { !hotspots.contains($0.edge) }
  }

  private func reveal() {
    fade?.cancel()
    guard marking == nil, !holder.isOpen else { return }
    if capsule.alpha < 1 { UIView.animate(withDuration: 0.2) { self.capsule.alpha = 1 } }
    guard !flow.exits(from: walk.current).isEmpty else { return }
    let work = DispatchWorkItem { [weak self] in UIView.animate(withDuration: 0.4) { self?.capsule.alpha = 0 } }
    fade = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
  }

  private func announce(_ text: String) {
    capsule.configuration?.title = text
    reveal()
  }

  private func received(_ event: BoardWebEvent, from board: String) {
    guard board == walk.current else { return }
    switch event {
    case .loaded, .ready:
      spinner.stopAnimating()
      revealCover()
      host?.received(event, from: board)
    case .failed:
      spinner.stopAnimating()
      revealCover()
      host?.received(event, from: board)
    case .hotspots(let present):
      hotspots = present
      update()
    case .hotspot(let edge):
      follow(edge)
    case .miss(let rects):
      missed(rects)
    default:
      host?.received(event, from: board)
    }
  }

  private func missed(_ rects: [HotspotRect]) {
    guard marking == nil, let spec = store.payload.canvas.boards[walk.current], !spec.interactive else { return }
    let exits = flow.exits(from: walk.current)
    if rects.isEmpty, exits.count == 1 { return take(exits[0]) }
    flash(rects)
  }

  private func flash(_ rects: [HotspotRect]) {
    guard let web else { return }
    holder.accessibilityValue = "flashed"
    for hotspot in rects {
      let frame = web.viewRect(hotspot.rect).insetBy(dx: -4, dy: -4)
      guard frame.width > 0, frame.intersects(web.bounds) else { continue }
      let ring = UIView(frame: frame)
      ring.isUserInteractionEnabled = false
      ring.layer.cornerRadius = 10
      ring.layer.cornerCurve = .continuous
      ring.layer.borderWidth = 2
      ring.layer.borderColor = Palette.accent.cgColor
      ring.backgroundColor = Palette.accent.withAlphaComponent(0.14)
      ring.alpha = 0
      web.addSubview(ring)
      UIView.animate(withDuration: 0.18) { ring.alpha = 1 } completion: { _ in
        UIView.animate(withDuration: 0.5, delay: 0.5) { ring.alpha = 0 } completion: { _ in ring.removeFromSuperview() }
      }
    }
  }

  @objc private func tappedMedia(_ tap: UITapGestureRecognizer) {
    guard media != nil, marking == nil, holder.bounds.contains(tap.location(in: holder)) else { return }
    let exits = flow.exits(from: walk.current)
    if exits.count == 1 { take(exits[0]) }
  }

  private func tappedCapsule() {
    if flow.exits(from: walk.current).isEmpty { restart(at: start) }
  }

  private func tappedNext() {
    let open = untaken
    if open.count == 1 { return take(open[0]) }
    guard !open.isEmpty else { return }
    choose(open, heading: title(of: walk.current), question: nil)
  }

  private func follow(_ edge: String) {
    guard let exit = flow.exit(edge) else { return }
    take(exit)
  }

  private func take(_ exit: FlowExit) {
    if let branch = flow.branch(exit.target) {
      let heading = String(localized: "artboard.flow.after \(title(of: walk.current)) \(exit.label ?? title(of: exit.target))")
      return choose(branch.exits, heading: heading, question: branch.text)
    }
    guard store.payload.canvas.boards[exit.target] != nil else { return }
    keepThumbnail()
    walk.go(to: exit.target)
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    show(exit.target, forward: true)
  }

  private func choose(_ exits: [FlowExit], heading: String, question: String?) {
    let rows = exits.map { exit in
      FlowBranchSheet.Row(exit: exit, title: exit.label ?? title(of: exit.target), target: title(of: exit.target), thumbnail: thumbnails[exit.target])
    }
    FlowBranchSheet.present(FlowBranchSheet(heading: heading, question: question, rows: rows) { [weak self] exit in self?.take(exit) }, from: self)
  }

  func goBack() {
    guard marking == nil else { return }
    keepThumbnail()
    if walk.back() {
      show(walk.current, forward: false)
    } else {
      host?.exitArtboard()
    }
  }

  @objc private func swipedBack(_ gesture: UIScreenEdgePanGestureRecognizer) {
    guard gesture.state == .ended, gesture.translation(in: view).x > 60 else { return }
    goBack()
  }

  private func keepThumbnail() {
    guard holder.bounds.width > 0 else { return }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let size = CGSize(width: 132, height: 132 * holder.bounds.height / holder.bounds.width)
    thumbnails[walk.current] = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      holder.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: false)
    }
  }
}
