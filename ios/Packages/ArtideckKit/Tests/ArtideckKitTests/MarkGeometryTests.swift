@testable import ArtideckKit
import Foundation
import Testing

struct MarkGeometryTests {
  let board = (w: 1280.0, h: 800.0)

  func point(_ x: Double, _ y: Double, offset: (Double, Double) = (0, 0), scale: Double) -> MarkPoint {
    MarkGeometry.boardPoint(viewX: x, viewY: y, offsetX: offset.0, offsetY: offset.1, scale: scale, boardWidth: board.w, boardHeight: board.h)
  }

  @Test func aViewPointBecomesABoardPointThroughScaleAndScroll() {
    #expect(point(100, 50, scale: 0.25) == MarkPoint(x: 400, y: 200))
    #expect(point(100, 50, offset: (0, 30), scale: 0.5) == MarkPoint(x: 200, y: 160))
    #expect(point(10.1, 10.3, scale: 0.3) == MarkPoint(x: 34, y: 34))
    #expect(point(0.125, 0.375, scale: 1) == MarkPoint(x: 0, y: 0))
    #expect(point(0.5, 1.5, scale: 1) == MarkPoint(x: 1, y: 2))
  }

  @Test func pointsOutsideTheBoardAreClampedToItsEdge() {
    #expect(point(-20, -5, scale: 0.5) == MarkPoint(x: 0, y: 0))
    #expect(point(5000, 5000, scale: 0.5) == MarkPoint(x: 1280, y: 800))
  }

  @Test func aDragMakesABoxWhicheverWayItGoes() {
    let a = MarkPoint(x: 300, y: 100), b = MarkPoint(x: 200, y: 40)
    #expect(MarkGeometry.box(a, b) == BoardMarkBox(x: 200, y: 40, w: 100, h: 60))
    #expect(MarkGeometry.mark(from: a, to: b, moved: true) == .box(BoardMarkBox(x: 200, y: 40, w: 100, h: 60)))
  }

  @Test func aTapOrAFlatDragPinsAPoint() {
    let a = MarkPoint(x: 300, y: 100)
    #expect(MarkGeometry.mark(from: a, to: MarkPoint(x: 310, y: 120), moved: false) == .pin(a))
    #expect(MarkGeometry.mark(from: a, to: MarkPoint(x: 300, y: 180), moved: true) == .pin(a))
  }

  @Test func draggingACornerKeepsTheOppositeOne() {
    let box = BoardMarkBox(x: 200, y: 40, w: 100, h: 60)
    #expect(MarkGeometry.adjust(box, corner: .bottomRight, to: MarkPoint(x: 400, y: 140)) == BoardMarkBox(x: 200, y: 40, w: 200, h: 100))
    #expect(MarkGeometry.adjust(box, corner: .topLeft, to: MarkPoint(x: 350, y: 120)) == BoardMarkBox(x: 300, y: 100, w: 50, h: 20))
    #expect(MarkGeometry.adjust(box, corner: .topRight, to: MarkPoint(x: 250, y: 0)) == BoardMarkBox(x: 200, y: 0, w: 50, h: 100))
  }

  @Test func aBoardBoxDrawsBackInViewSpace() {
    let rect = MarkGeometry.viewRect(BoardMarkBox(x: 200, y: 40, w: 100, h: 60), offsetX: 0, offsetY: 10, scale: 0.5)
    #expect(rect.x == 100 && rect.y == 10 && rect.w == 50 && rect.h == 30)
  }

  @Test func marksBecomeTheWebAnchors() throws {
    let anchors = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard-anchors.json"))
    let box = try #require(anchors["boxes"]?[0])
    let op = MarkGeometry.op(.box(BoardMarkBox(x: 200, y: 40, w: 100, h: 60)), page: "r2", board: "card-a", text: "这里")
    #expect(op.hubOp["anchor"] == box["anchor"])
    let pin = MarkGeometry.op(.pin(MarkPoint(x: 12, y: 30)), page: "r2", board: "card-a", text: "这里")
    #expect(pin.hubOp["anchor"] == anchors["pins"]?[0]?["anchor"])
  }
}
