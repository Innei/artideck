import Foundation

public enum CanvasViewport {
  public static let limit = 6
  public static let minimumWidth = 120.0

  public static func mounted(_ boards: [(String, BoardRect)], visible: BoardRect, zoom: Double, limit: Int = limit, minimumWidth: Double = minimumWidth) -> [String] {
    let centreX = visible.x + visible.w / 2
    let centreY = visible.y + visible.h / 2
    var candidates: [(id: String, distance: Double)] = []
    for (id, rect) in boards where rect.w * zoom >= minimumWidth && overlaps(rect, visible) {
      let dx = rect.x + rect.w / 2 - centreX
      let dy = rect.y + rect.h / 2 - centreY
      candidates.append((id, (dx * dx + dy * dy).squareRoot()))
    }
    candidates.sort { $0.distance != $1.distance ? $0.distance < $1.distance : $0.id < $1.id }
    return candidates.prefix(limit).map(\.id)
  }

  static func overlaps(_ a: BoardRect, _ b: BoardRect) -> Bool {
    let horizontal = a.x < b.x + b.w && a.x + a.w > b.x
    let vertical = a.y < b.y + b.h && a.y + a.h > b.y
    return horizontal && vertical
  }

  public static func bounds(_ rects: [BoardRect], margin: Double) -> BoardRect {
    guard let first = rects.first else { return BoardRect(x: 0, y: 0, w: 0, h: 0) }
    var minX = first.x, minY = first.y, maxX = first.x + first.w, maxY = first.y + first.h
    for rect in rects.dropFirst() {
      minX = min(minX, rect.x)
      minY = min(minY, rect.y)
      maxX = max(maxX, rect.x + rect.w)
      maxY = max(maxY, rect.y + rect.h)
    }
    return BoardRect(x: minX - margin, y: minY - margin, w: maxX - minX + margin * 2, h: maxY - minY + margin * 2)
  }

  public static func fitZoom(content: BoardRect, viewport: (width: Double, height: Double)) -> Double {
    guard content.w > 0, content.h > 0 else { return 1 }
    return min(viewport.width / content.w, viewport.height / content.h)
  }
}
