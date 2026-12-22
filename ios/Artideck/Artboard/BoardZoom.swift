import ArtideckKit
import UIKit

/// A board view as large as the screen that keeps its board where the card is.
@MainActor
protocol StagedBoard: UIView {
  func place(on stage: BoardStage?)
  func endZoom()
}

/// The window a board is seen through: its card at rest, the whole screen while it is zoomed.
final class BoardClip: UIView {
  private let radius: CGFloat
  private let colors: (card: UIColor, screen: UIColor)
  private var screen = CGRect.zero
  private var card = CGRect.zero
  private(set) var isOpen = false
  private(set) var board: (any StagedBoard)?

  init(radius: CGFloat, card: UIColor, screen: UIColor) {
    self.radius = radius
    colors = (card, screen)
    super.init(frame: .zero)
    clipsToBounds = true
    layer.cornerCurve = .continuous
  }

  required init?(coder: NSCoder) { nil }

  func show(_ next: any StagedBoard) {
    if board !== next {
      board?.endZoom()
      if board?.superview === self { board?.removeFromSuperview() }
      board = next
    }
    if next.superview !== self { insertSubview(next, at: 0) }
    arrange()
  }

  func place(screen: CGRect, card: CGRect, boardSize: CGSize, covered: UIEdgeInsets) {
    self.screen = screen
    self.card = card
    arrange()
    let inScreen = card.offsetBy(dx: -screen.minX, dy: -screen.minY)
    if board?.superview === self {
      board?.place(on: BoardStage(screen: screen.size, card: inScreen, boardSize: boardSize, covered: (covered.top, covered.bottom)))
    }
  }

  func open(_ on: Bool) {
    isOpen = on
    arrange()
  }

  /// Fingers rarely both land on a small card, so the whole screen takes the pinch, unless something
  /// such as the marking overlay is on the board.
  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    guard let board, subviews.last === board else { return super.point(inside: point, with: event) }
    return board.frame.contains(point)
  }

  private func arrange() {
    frame = isOpen ? screen : card
    layer.cornerRadius = isOpen ? 0 : radius
    backgroundColor = isOpen ? colors.screen : colors.card
    guard let board, board.superview === self else { return }
    board.frame = CGRect(origin: CGPoint(x: screen.minX - frame.minX, y: screen.minY - frame.minY), size: screen.size)
  }
}

/// Carries a pinch on a board over the whole screen and puts the board back in its card.
@MainActor
final class BoardZoom {
  private static let rested: CGFloat = 1.02
  private let scroll: UIScrollView
  private weak var board: UIView?
  private(set) var stage: BoardStage?
  private(set) var isZoomed = false
  var onChange: ((Bool) -> Void)?

  init(_ scroll: UIScrollView, of board: UIView) {
    self.scroll = scroll
    self.board = board
    scroll.topEdgeEffect.isHidden = true
    scroll.bottomEdgeEffect.isHidden = true
  }

  /// Answers whether the board has to be laid out again.
  func lay(out next: BoardStage?) -> Bool {
    guard next != stage else { return false }
    end(animated: false)
    stage = next
    return true
  }

  /// The board follows the fingers freely until they let go.
  func began() {
    guard let stage else { return }
    let room = max(stage.screen.width, stage.screen.height)
    scroll.contentInset = UIEdgeInsets(top: room, left: room, bottom: room, right: room)
  }

  func changed() {
    guard stage != nil, !isZoomed, scroll.zoomScale > Self.rested else { return }
    open()
  }

  func ended() {
    guard let stage else { return }
    let zoom = scroll.zoomScale
    guard zoom > Self.rested else { return end(animated: true) }
    scroll.setContentOffset(scroll.contentOffset, animated: false)
    settle(zoom, at: stage.clamped(scroll.contentOffset, zoom: zoom))
  }

  private func zoom(to zoom: CGFloat, at point: CGPoint) {
    guard let stage else { return }
    let target = stage.offset(zooming: scroll.zoomScale, to: zoom, at: point, offset: scroll.contentOffset)
    began()
    open()
    settle(zoom, at: target)
  }

  func toggle(at point: CGPoint) {
    if isZoomed { end(animated: true) } else { zoom(to: 2.5, at: point) }
  }

  func end(animated: Bool) {
    let was = isZoomed
    isZoomed = false
    let put = { [self] in
      if scroll.zoomScale != 1 { scroll.setZoomScale(1, animated: false) }
      scroll.contentInset = .zero
      if let stage { scroll.contentOffset = stage.clamped(scroll.contentOffset, zoom: 1) }
      if was { (board?.superview as? BoardClip)?.open(false) }
    }
    if animated { animate(put) } else { put() }
    if was { onChange?(false) }
  }

  private func open() {
    guard !isZoomed else { return }
    isZoomed = true
    animate { (self.board?.superview as? BoardClip)?.open(true) }
    onChange?(true)
  }

  private func settle(_ zoom: CGFloat, at offset: CGPoint) {
    guard let insets = stage?.insets(zoom: zoom) else { return }
    animate { [self] in
      if scroll.zoomScale != zoom { scroll.setZoomScale(zoom, animated: false) }
      scroll.contentInset = UIEdgeInsets(top: insets.top, left: insets.left, bottom: insets.bottom, right: insets.right)
      scroll.contentOffset = offset
    }
  }

  private func animate(_ changes: @escaping () -> Void) {
    UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction], animations: changes)
  }
}
