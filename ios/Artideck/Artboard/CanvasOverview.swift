import ArtideckKit
import UIKit

final class CanvasOverview: UIViewController, UIScrollViewDelegate {
  private let store: ArtboardStore
  private let current: String?
  private let heading: String
  private let onPick: (String) -> Void
  private let onPlay: (() -> Void)?
  private let scroll = UIScrollView()
  private let canvas = UIView()
  private let pool = BoardWebViewPool(capacity: CanvasViewport.limit, dataStore: WebSessions.shared.dataStore)
  private var media: [String: MediaBoardView] = [:]
  private var placeholders: [String: BoardPlaceholder] = [:]
  private var groups: [(group: OverviewLayout.Group, frame: UIView, label: UILabel)] = []
  private var layout = OverviewLayout(sections: [], height: 0)
  private var builtWidth: CGFloat = 0
  private var placed = false
  private let footer = OverviewFooter()
  private let hint = UIVisualEffectView(effect: UIGlassEffect())

  init(store: ArtboardStore, current: String?, title: String, onPlay: (() -> Void)? = nil, onPick: @escaping (String) -> Void) {
    self.store = store
    self.current = current
    heading = title
    self.onPlay = onPlay
    self.onPick = onPick
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  static func present(from host: UIViewController, store: ArtboardStore, current: String?, title: String, onPlay: (() -> Void)? = nil, onPick: @escaping (String) -> Void) {
    let navigation = UINavigationController(rootViewController: CanvasOverview(store: store, current: current, title: title, onPlay: onPlay, onPick: onPick))
    navigation.modalPresentationStyle = .fullScreen
    host.present(navigation, animated: true)
  }

  private var round: RoundInfo? {
    guard let current, let question = store.model.question(of: current) else { return nil }
    return ArtboardRounds.roundOfGroup(store.model.choiceRounds, group: question.id)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Self.dots
    navigationItem.titleView = titleView()
    let back = UIBarButtonItem(image: UIImage(systemName: "chevron.left"), primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    back.accessibilityLabel = String(localized: "artboard.overview.back")
    navigationItem.leftBarButtonItem = back
    if let onPlay {
      let play = UIBarButtonItem(image: UIImage(systemName: "play"), primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) { onPlay() } })
      play.accessibilityLabel = String(localized: "artboard.flow.play")
      play.accessibilityIdentifier = "artboard.overview.play"
      navigationItem.rightBarButtonItem = play
    }
    scroll.delegate = self
    scroll.frame = view.bounds
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scroll.minimumZoomScale = 0.5
    scroll.maximumZoomScale = 3
    scroll.alwaysBounceVertical = true
    scroll.accessibilityIdentifier = "artboard.overview"
    view.addSubview(scroll)
    scroll.addSubview(canvas)
    setUpChrome()
  }

  private func titleView() -> UIView {
    let name = UILabel()
    name.text = heading
    name.font = .scaled(15, .semibold)
    name.adjustsFontForContentSizeCategory = true
    name.textColor = Palette.text
    let sub = UILabel()
    sub.font = .scaled(12)
    sub.adjustsFontForContentSizeCategory = true
    sub.textColor = Palette.textSecondary
    if let current, let round = store.model.round(containing: current) {
      sub.text = String(localized: "artboard.subtitle \(round.title) \(round.questions.count)")
    }
    let stack = UIStackView(arrangedSubviews: [name, sub])
    stack.axis = .vertical
    stack.alignment = .center
    return stack
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    guard view.bounds.width > 0, view.bounds.width != builtWidth else { return }
    builtWidth = view.bounds.width
    scroll.zoomScale = 1
    build()
    if !placed {
      placed = true
      let section = current.flatMap { store.model.round(containing: $0)?.id }.flatMap { id in layout.sections.first { $0.id == id } }
      let inset = scroll.adjustedContentInset
      let limit = max(-inset.top, scroll.contentSize.height + inset.bottom - scroll.bounds.height)
      scroll.contentOffset = CGPoint(x: 0, y: min(limit, (section?.label.y ?? 22) - 22 - inset.top))
    }
    mount()
  }

  private func build() {
    canvas.subviews.forEach { $0.removeFromSuperview() }
    placeholders = [:]
    groups = []
    let boards = store.model.canvas.boards
    let sizes = boards.mapValues { ($0.rect.w, $0.rect.h) }
    layout = OverviewLayout.make(store.model.rounds, sizes: sizes, width: view.bounds.width)
    canvas.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: layout.height)
    scroll.contentSize = canvas.frame.size
    for section in layout.sections {
      let title = UILabel(frame: Self.rect(section.label))
      title.text = section.title
      title.font = .scaled(20, .bold)
      title.adjustsFontForContentSizeCategory = true
      title.textColor = Palette.text
      canvas.addSubview(title)
      for group in section.groups {
        let frame = UIView(frame: Self.rect(group.frame))
        frame.layer.cornerRadius = 12
        frame.layer.cornerCurve = .continuous
        frame.layer.borderWidth = 1
        let label = UILabel(frame: Self.rect(group.label))
        label.font = .scaled(12, .semibold)
        label.adjustsFontForContentSizeCategory = true
        canvas.addSubview(frame)
        canvas.addSubview(label)
        groups.append((group, frame, label))
        for board in group.boards {
          let placeholder = BoardPlaceholder(board: board.id, title: boards[board.id]?.title ?? board.id)
          placeholder.frame = Self.rect(board.rect)
          placeholder.onTap = { [weak self] in
            self?.dismiss(animated: true) { self?.onPick(board.id) }
          }
          placeholders[board.id] = placeholder
          canvas.addSubview(placeholder)
        }
      }
    }
    decorate()
  }

  private static func rect(_ rect: BoardRect) -> CGRect {
    CGRect(x: rect.x, y: rect.y, width: rect.w, height: rect.h)
  }

  private func decorate() {
    let question = current.flatMap { store.model.question(of: $0)?.id }
    for (group, frame, label) in groups {
      let found = Choices.groupChoice(store.model.threads, group: group.id, recommend: store.model.canvas.groups[group.id]?.recommend ?? [])
      let chosen = found.byRecommendation ? [] : found.choices
      let ids = group.boards.map(\.id)
      let letters = chosen.compactMap { id in ids.firstIndex(of: id).map { String(Character(UnicodeScalar(UInt8(65 + min($0, 25))))) } }
      label.text = letters.isEmpty ? group.title : String(localized: "artboard.overview.picked \(group.title) \(letters.joined(separator: ", "))")
      let isCurrent = group.id == question
      label.textColor = isCurrent ? Palette.accent : Palette.textSecondary
      frame.layer.borderColor = (isCurrent ? Palette.accent : Palette.separator).resolvedColor(with: traitCollection).cgColor
      frame.backgroundColor = isCurrent ? Palette.accent.withAlphaComponent(0.06) : .clear
      for id in ids { placeholders[id]?.show(chosen: chosen.contains(id)) }
    }
  }

  func viewForZooming(in scrollView: UIScrollView) -> UIView? { canvas }
  func scrollViewDidScroll(_ scrollView: UIScrollView) { mount() }
  func scrollViewDidZoom(_ scrollView: UIScrollView) { mount() }

  private func mount() {
    let zoom = scroll.zoomScale
    guard zoom > 0 else { return }
    let visible = BoardRect(
      x: scroll.contentOffset.x / zoom, y: scroll.contentOffset.y / zoom,
      w: scroll.bounds.width / zoom, h: scroll.bounds.height / zoom
    )
    let boards = layout.sections.flatMap { $0.groups.flatMap { $0.boards.map { ($0.id, $0.rect) } } }
    let chosen = CanvasViewport.mounted(boards, visible: visible, zoom: zoom, minimumWidth: 100)
    let keep = Set(chosen)
    for (id, placeholder) in placeholders where !keep.contains(id) && placeholder.content != nil {
      placeholder.detach()
      media[id]?.pause()
    }
    for id in chosen {
      guard let placeholder = placeholders[id], placeholder.content == nil, let spec = store.model.canvas.boards[id],
        let url = BoardSource.url(contentBase: store.contentBase, board: spec, version: store.payload.versions[spec.file] ?? 0, runtimeVersion: store.payload.runtimeVersion)
      else { continue }
      if spec.isMedia {
        let view = media[id] ?? MediaBoardView()
        media[id] = view
        view.zoomable = false
        view.show(spec, url: url)
        view.resume()
        placeholder.attach(view)
      } else {
        let web = pool.view(for: id, keeping: keep)
        web.zoomable = false
        web.show(boardId: id, board: spec, url: url, runtimeVersion: store.payload.runtimeVersion)
        placeholder.attach(web)
      }
    }
  }

  private func setUpChrome() {
    let text = UILabel()
    text.text = String(localized: "artboard.overview.hint")
    text.font = .scaled(12)
    text.adjustsFontForContentSizeCategory = true
    text.textColor = Palette.textSecondary
    hint.layer.cornerRadius = 12
    hint.layer.cornerCurve = .continuous
    hint.clipsToBounds = true
    hint.isUserInteractionEnabled = false
    for item in [hint, text, footer] as [UIView] { item.translatesAutoresizingMaskIntoConstraints = false }
    hint.contentView.addSubview(text)
    view.addSubview(hint)
    var constraints = [
      text.topAnchor.constraint(equalTo: hint.contentView.topAnchor, constant: 6),
      text.bottomAnchor.constraint(equalTo: hint.contentView.bottomAnchor, constant: -6),
      text.leadingAnchor.constraint(equalTo: hint.contentView.leadingAnchor, constant: 10),
      text.trailingAnchor.constraint(equalTo: hint.contentView.trailingAnchor, constant: -10),
      hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
    ]
    if let info = round {
      view.addSubview(footer)
      footer.onSubmit = { [weak self] in self?.send(info) }
      showFooter(info)
      constraints += [
        footer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
        footer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
        footer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        hint.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
      ]
    } else {
      constraints.append(hint.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12))
    }
    NSLayoutConstraint.activate(constraints)
  }

  private func showFooter(_ info: RoundInfo) {
    let counted = store.model.progress(of: info)
    let missing = store.model.unanswered(in: info).map { store.model.canvas.groups[$0]?.title ?? $0 }
    let submission = Choices.roundSubmission(store.model.threads, round: info.id)
    footer.show(state: Choices.state(of: info, threads: store.model.threads), received: submission.received != nil, correcting: submission.corrects != nil, chosen: counted.chosen, total: counted.total, missing: missing, canAct: store.canAct)
  }

  private func send(_ info: RoundInfo) {
    let submitted = Choices.state(of: info, threads: store.model.threads) == .submitted
    footer.hold()
    Task {
      let sent = await store.send(.submit(page: info.page, round: info.id, submit: !submitted))
      showFooter(info)
      decorate()
      if !sent { failed() }
    }
  }

  /// The same notice the question bar gives when a send does not get through.
  private func failed() {
    let alert = UIAlertController(title: String(localized: "artboard.sendFailed"), message: nil, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "OK", style: .default))
    present(alert, animated: true)
  }

  private static let dots = UIColor { traits in
    let size = CGSize(width: 16, height: 16)
    let image = UIGraphicsImageRenderer(size: size).image { context in
      Palette.surface.resolvedColor(with: traits).setFill()
      context.fill(CGRect(origin: .zero, size: size))
      Palette.separator.resolvedColor(with: traits).setFill()
      context.cgContext.fillEllipse(in: CGRect(x: 7, y: 7, width: 2, height: 2))
    }
    return UIColor(patternImage: image)
  }
}
