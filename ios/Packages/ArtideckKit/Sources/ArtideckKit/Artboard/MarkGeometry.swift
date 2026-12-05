import Foundation

public struct MarkPoint: Equatable, Sendable {
  public var x: Double
  public var y: Double

  public init(x: Double, y: Double) {
    self.x = x
    self.y = y
  }
}

public enum PhoneMark: Equatable, Sendable {
  case pin(MarkPoint)
  case box(BoardMarkBox)
}

public enum MarkGeometry {
  public enum Corner: Sendable, CaseIterable { case topLeft, topRight, bottomLeft, bottomRight }

  public static let tapSlop = 8.0

  private static func clamp(_ value: Double, _ max: Double) -> Double {
    jsRound(Swift.min(max, Swift.max(0, value)))
  }

  public static func boardPoint(viewX: Double, viewY: Double, offsetX: Double, offsetY: Double, scale: Double, boardWidth: Double, boardHeight: Double) -> MarkPoint {
    guard scale > 0 else { return MarkPoint(x: 0, y: 0) }
    return MarkPoint(x: clamp((viewX + offsetX) / scale, boardWidth), y: clamp((viewY + offsetY) / scale, boardHeight))
  }

  public static func box(_ a: MarkPoint, _ b: MarkPoint) -> BoardMarkBox {
    BoardMarkBox(x: Swift.min(a.x, b.x), y: Swift.min(a.y, b.y), w: abs(b.x - a.x), h: abs(b.y - a.y))
  }

  public static func mark(from: MarkPoint, to: MarkPoint, moved: Bool) -> PhoneMark {
    let made = box(from, to)
    return moved && made.w > 0 && made.h > 0 ? .box(made) : .pin(from)
  }

  public static func adjust(_ box: BoardMarkBox, corner: Corner, to point: MarkPoint) -> BoardMarkBox {
    let right = box.x + box.w, bottom = box.y + box.h
    let opposite: MarkPoint = switch corner {
    case .topLeft: MarkPoint(x: right, y: bottom)
    case .topRight: MarkPoint(x: box.x, y: bottom)
    case .bottomLeft: MarkPoint(x: right, y: box.y)
    case .bottomRight: MarkPoint(x: box.x, y: box.y)
    }
    return self.box(opposite, point)
  }

  public static func viewRect(_ box: BoardMarkBox, offsetX: Double, offsetY: Double, scale: Double) -> (x: Double, y: Double, w: Double, h: Double) {
    (box.x * scale - offsetX, box.y * scale - offsetY, box.w * scale, box.h * scale)
  }

  public static func op(_ mark: PhoneMark, page: String, board: String, text: String) -> BoardOp {
    switch mark {
    case .pin(let point): .pin(page: page, board: board, x: point.x, y: point.y, text: text)
    case .box(let box): .box(page: page, board: board, box: box, text: text)
    }
  }
}
