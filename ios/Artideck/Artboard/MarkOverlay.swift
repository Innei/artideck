import ArtideckKit
import UIKit
import WebKit

final class MarkOverlay: UIView {
  var onChange: ((PhoneMark?) -> Void)?
  private(set) var mark: PhoneMark?
  private weak var board: BoardWebView?
  private let boardSize: CGSize
  private let outline = CAShapeLayer()
  private let handles = [UIView(), UIView()]
  private let dot = UILabel()
  private var start: MarkPoint?
  private var adjusting: MarkGeometry.Corner?

  init(board: BoardWebView, boardSize: CGSize) {
    self.board = board
    self.boardSize = boardSize
    super.init(frame: board.superview?.bounds ?? board.frame)
    accessibilityIdentifier = "artboard.mark.overlay"
    outline.strokeColor = Palette.accent.cgColor
    outline.fillColor = Palette.accent.withAlphaComponent(0.1).cgColor
    outline.lineWidth = 2
    outline.lineDashPattern = [6, 4]
    layer.addSublayer(outline)
    for handle in handles {
      handle.bounds = CGRect(x: 0, y: 0, width: 12, height: 12)
      handle.backgroundColor = .white
      handle.layer.cornerRadius = 6
      handle.layer.borderColor = Palette.accent.cgColor
      handle.layer.borderWidth = 2
      handle.isHidden = true
      addSubview(handle)
    }
    dot.bounds = CGRect(x: 0, y: 0, width: 24, height: 24)
    dot.backgroundColor = Palette.accent
    dot.layer.cornerRadius = 12
    dot.clipsToBounds = true
    dot.isHidden = true
    addSubview(dot)
    addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(panned(_:))))
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
  }

  required init?(coder: NSCoder) { nil }

  private var mapping: (offset: CGPoint, scale: Double)? {
    guard let board, boardSize.width > 0 else { return nil }
    let (origin, scale) = board.placement
    let scrolled = board.webView.scrollView.contentOffset
    let offset = CGPoint(x: scrolled.x + frame.minX - board.frame.minX - origin.x, y: scrolled.y + frame.minY - board.frame.minY - origin.y)
    return (offset, Double(scale))
  }

  private func boardPoint(_ point: CGPoint) -> MarkPoint? {
    guard let mapping else { return nil }
    return MarkGeometry.boardPoint(
      viewX: point.x, viewY: point.y, offsetX: mapping.offset.x, offsetY: mapping.offset.y,
      scale: mapping.scale, boardWidth: boardSize.width, boardHeight: boardSize.height
    )
  }

  private func viewRect(_ box: BoardMarkBox) -> CGRect {
    guard let mapping else { return .zero }
    let rect = MarkGeometry.viewRect(box, offsetX: mapping.offset.x, offsetY: mapping.offset.y, scale: mapping.scale)
    return CGRect(x: rect.x, y: rect.y, width: rect.w, height: rect.h)
  }

  @objc private func tapped(_ gesture: UITapGestureRecognizer) {
    guard let point = boardPoint(gesture.location(in: self)) else { return }
    set(.pin(point))
  }

  @objc private func panned(_ gesture: UIPanGestureRecognizer) {
    let location = gesture.location(in: self)
    switch gesture.state {
    case .began:
      let origin = CGPoint(x: location.x - gesture.translation(in: self).x, y: location.y - gesture.translation(in: self).y)
      adjusting = corner(near: origin)
      start = adjusting == nil ? boardPoint(origin) : nil
    case .changed, .ended:
      guard let point = boardPoint(location) else { return }
      if let adjusting, case .box(let box) = mark {
        set(.box(MarkGeometry.adjust(box, corner: adjusting, to: point)), notify: gesture.state == .ended)
      } else if let start {
        set(MarkGeometry.mark(from: start, to: point, moved: true), notify: gesture.state == .ended)
      }
      if gesture.state == .ended {
        adjusting = nil
        start = nil
      }
    default:
      adjusting = nil
      start = nil
    }
  }

  private func corner(near point: CGPoint) -> MarkGeometry.Corner? {
    guard case .box(let box) = mark else { return nil }
    let rect = viewRect(box)
    let reach: CGFloat = 28
    if hypot(point.x - rect.minX, point.y - rect.minY) < reach { return .topLeft }
    if hypot(point.x - rect.maxX, point.y - rect.maxY) < reach { return .bottomRight }
    return nil
  }

  private func set(_ next: PhoneMark?, notify: Bool = true) {
    mark = next
    redraw()
    if notify { onChange?(next) }
  }

  func preview() async -> UIImage? {
    guard let web = board?.webView else { return nil }
    let rect: CGRect
    switch mark {
    case .box(let box):
      rect = viewRect(box)
    case .pin(let point):
      let at = viewRect(BoardMarkBox(x: point.x, y: point.y, w: 0, h: 0)).origin
      rect = CGRect(x: at.x - 52, y: at.y - 36, width: 104, height: 72)
    case nil:
      return nil
    }
    let config = WKSnapshotConfiguration()
    config.rect = convert(rect, to: web).intersection(web.bounds)
    guard !config.rect.isEmpty else { return nil }
    return try? await web.takeSnapshot(configuration: config)
  }

  func redraw() {
    outline.path = nil
    handles.forEach { $0.isHidden = true }
    dot.isHidden = true
    switch mark {
    case .box(let box):
      let rect = viewRect(box)
      outline.path = UIBezierPath(roundedRect: rect, cornerRadius: 6).cgPath
      handles[0].center = CGPoint(x: rect.minX, y: rect.minY)
      handles[1].center = CGPoint(x: rect.maxX, y: rect.maxY)
      handles.forEach { $0.isHidden = false }
    case .pin(let point):
      let rect = viewRect(BoardMarkBox(x: point.x, y: point.y, w: 0, h: 0))
      dot.center = rect.origin
      dot.isHidden = false
    case nil:
      break
    }
  }
}

@MainActor
final class MarkSession {
  private let host: UIView
  private let overlay: MarkOverlay
  private let banner = UIButton(configuration: .glass())
  private let composer = MarkComposer()
  private weak var header: UIView?
  private let page: String
  private let board: String
  private let send: (BoardOp) async -> Bool
  private let ended: () -> Void

  init(host: UIView, web: BoardWebView, header: UIView?, board: String, boardSize: CGSize, page: String, send: @escaping (BoardOp) async -> Bool, ended: @escaping () -> Void) {
    self.host = host
    self.header = header
    self.page = page
    self.board = board
    self.send = send
    self.ended = ended
    overlay = MarkOverlay(board: web, boardSize: boardSize)
    web.superview?.addSubview(overlay)
    overlay.onChange = { [weak self] mark in self?.changed(mark) }

    var config = UIButton.Configuration.glass()
    var label = AttributedString(String(localized: "artboard.mark.banner") + " · ")
    label.foregroundColor = Palette.text
    var cancel = AttributedString(String(localized: "artboard.mark.cancel"))
    cancel.foregroundColor = Palette.accent
    config.attributedTitle = label + cancel
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(14)
      return next
    }
    config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14)
    banner.configuration = config
    banner.maximumContentSizeCategory = TypeRange.chrome
    banner.followsTextSize()
    banner.accessibilityIdentifier = "artboard.mark.cancel"
    banner.addAction(UIAction { [weak self] _ in self?.end() }, for: .primaryActionTriggered)
    composer.onSend = { [weak self] text in self?.submit(text) }
    composer.isHidden = true
    for view in [banner, composer] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      host.addSubview(view)
    }
    header?.isHidden = true
    let row = header.map { banner.centerYAnchor.constraint(equalTo: $0.centerYAnchor) }
      ?? banner.topAnchor.constraint(equalTo: host.safeAreaLayoutGuide.topAnchor, constant: 12)
    NSLayoutConstraint.activate([
      banner.centerXAnchor.constraint(equalTo: host.centerXAnchor),
      banner.heightAnchor.constraint(equalToConstant: 36),
      row,
      composer.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 12),
      composer.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -12),
      composer.bottomAnchor.constraint(equalTo: host.keyboardLayoutGuide.topAnchor, constant: -10),
    ])
  }

  private func changed(_ mark: PhoneMark?) {
    guard mark != nil else { return }
    composer.isHidden = false
    composer.show(preview: nil, placeholder: String(localized: "artboard.mark.placeholder"))
    composer.focus()
    Task {
      let image = await overlay.preview()
      composer.show(preview: image, placeholder: String(localized: "artboard.mark.placeholder"))
    }
  }

  private func submit(_ text: String) {
    guard let mark = overlay.mark else { return }
    composer.busy = true
    Task {
      let sent = await send(MarkGeometry.op(mark, page: page, board: board, text: text))
      composer.busy = false
      if sent { end() }
    }
  }

  func end() {
    host.endEditing(true)
    header?.isHidden = false
    overlay.removeFromSuperview()
    banner.removeFromSuperview()
    composer.removeFromSuperview()
    ended()
  }
}
