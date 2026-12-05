@testable import ArtideckKit
import Foundation
import Testing

struct CanvasViewportTests {
  func boards(_ count: Int) -> [(String, BoardRect)] {
    (0..<count).map { ("b\($0)", BoardRect(x: Double($0) * 1000, y: 0, w: 800, h: 600)) }
  }

  @Test func mountsOnlyBoardsOnScreenAndLargeEnough() {
    let all = boards(4)
    let visible = BoardRect(x: 0, y: 0, w: 1900, h: 800)
    #expect(CanvasViewport.mounted(all, visible: visible, zoom: 0.5) == ["b1", "b0"])
    #expect(CanvasViewport.mounted(all, visible: visible, zoom: 0.1).isEmpty)
  }

  @Test func keepsTheSixNearestTheCentre() {
    let all = boards(10)
    let visible = BoardRect(x: 0, y: 0, w: 10000, h: 600)
    #expect(CanvasViewport.mounted(all, visible: visible, zoom: 1) == ["b5", "b4", "b6", "b3", "b7", "b2"])
  }

  @Test func breaksTiesById() {
    let all = [("b", BoardRect(x: 0, y: 0, w: 200, h: 200)), ("a", BoardRect(x: 400, y: 0, w: 200, h: 200))]
    #expect(CanvasViewport.mounted(all, visible: BoardRect(x: 0, y: 0, w: 600, h: 200), zoom: 1) == ["a", "b"])
  }

  @Test func boundsCoverBoardsGroupsAndNotesWithAMargin() {
    let bounds = CanvasViewport.bounds([BoardRect(x: 100, y: 50, w: 200, h: 100), BoardRect(x: -40, y: 300, w: 10, h: 10)], margin: 20)
    #expect(bounds == BoardRect(x: -60, y: 30, w: 380, h: 300))
    #expect(CanvasViewport.bounds([], margin: 20) == BoardRect(x: 0, y: 0, w: 0, h: 0))
  }

  @Test func fitZoomShowsTheWholePageWidth() {
    #expect(CanvasViewport.fitZoom(content: BoardRect(x: 0, y: 0, w: 2000, h: 500), viewport: (400, 800)) == 0.2)
    #expect(CanvasViewport.fitZoom(content: BoardRect(x: 0, y: 0, w: 100, h: 4000), viewport: (400, 800)) == 0.2)
  }
}
