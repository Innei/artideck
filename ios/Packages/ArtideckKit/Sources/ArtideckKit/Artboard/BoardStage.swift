import CoreGraphics

/// A board shown as a card on a screen it can be zoomed across.
///
/// The board sits in a page as large as the screen, or larger when the card cuts a tall board off.
/// At rest the card is a window on that page; zoomed in, the whole screen is.
public struct BoardStage: Equatable, Sendable {
  public struct Offsets: Equatable, Sendable {
    public var x: ClosedRange<CGFloat>
    public var y: ClosedRange<CGFloat>
  }

  public struct Insets: Equatable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat
  }

  public var screen: CGSize
  public var card: CGRect
  public var boardHeight: CGFloat
  /// What the notch and the home indicator cover.
  public var covered: (top: CGFloat, bottom: CGFloat)

  public init(screen: CGSize, card: CGRect, boardSize: CGSize, covered: (top: CGFloat, bottom: CGFloat) = (0, 0)) {
    self.screen = screen
    self.card = card
    self.covered = covered
    boardHeight = boardSize.width > 0 ? boardSize.height * card.width / boardSize.width : card.height
  }

  public static func == (a: BoardStage, b: BoardStage) -> Bool {
    a.screen == b.screen && a.card == b.card && a.boardHeight == b.boardHeight && a.covered == b.covered
  }

  public var page: CGSize {
    CGSize(width: screen.width, height: screen.height + max(0, boardHeight - card.height))
  }

  /// The board in the page at zoom 1.
  public var board: CGRect {
    CGRect(x: card.minX, y: card.minY, width: card.width, height: boardHeight)
  }

  /// How far the page scrolls: at rest what the card cut off, zoomed in each edge of the board to the
  /// edge of the screen, or its middle to the middle where it is smaller.
  public func offsets(zoom: CGFloat) -> Offsets {
    guard zoom > 1 else { return Offsets(x: 0...0, y: 0...(page.height - screen.height)) }
    return Offsets(
      x: Self.travel(from: board.minX * zoom, length: board.width * zoom, room: screen.width, before: 0, after: 0),
      y: Self.travel(from: board.minY * zoom, length: board.height * zoom, room: screen.height, before: covered.top, after: covered.bottom)
    )
  }

  private static func travel(from start: CGFloat, length: CGFloat, room: CGFloat, before: CGFloat, after: CGFloat) -> ClosedRange<CGFloat> {
    let free = room - before - after
    if length <= free {
      let middle = start + length / 2 - before - free / 2
      return middle...middle
    }
    return (start - before)...(start + length + after - room)
  }

  /// The scroll view insets that allow those offsets.
  public func insets(zoom: CGFloat) -> Insets {
    let offsets = offsets(zoom: zoom)
    return Insets(
      top: -offsets.y.lowerBound,
      left: -offsets.x.lowerBound,
      bottom: offsets.y.upperBound + screen.height - page.height * zoom,
      right: offsets.x.upperBound + screen.width - page.width * zoom
    )
  }

  public func clamped(_ offset: CGPoint, zoom: CGFloat) -> CGPoint {
    let offsets = offsets(zoom: zoom)
    return CGPoint(
      x: min(max(offset.x, offsets.x.lowerBound), offsets.x.upperBound),
      y: min(max(offset.y, offsets.y.lowerBound), offsets.y.upperBound)
    )
  }

  /// The offset that keeps a point of the screen over the same spot of the board after zooming.
  public func offset(zooming from: CGFloat, to zoom: CGFloat, at point: CGPoint, offset: CGPoint) -> CGPoint {
    let spot = CGPoint(x: (offset.x + point.x) / from, y: (offset.y + point.y) / from)
    return clamped(CGPoint(x: spot.x * zoom - point.x, y: spot.y * zoom - point.y), zoom: zoom)
  }
}
