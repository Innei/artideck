@testable import ArtideckKit
import CoreGraphics
import Testing

struct BoardStageTests {
  private let screen = CGSize(width: 400, height: 800)

  /// A desktop screenshot: 360 x 225 in a card 120 below the top.
  private var wide: BoardStage {
    BoardStage(screen: screen, card: CGRect(x: 20, y: 120, width: 360, height: 225), boardSize: CGSize(width: 1440, height: 900), covered: (60, 40))
  }

  /// A phone board 720 high, of which the card shows 500.
  private var tall: BoardStage {
    BoardStage(screen: screen, card: CGRect(x: 20, y: 120, width: 360, height: 500), boardSize: CGSize(width: 400, height: 800), covered: (60, 40))
  }

  @Test func atRestABoardThatFitsItsCardStaysPut() {
    #expect(wide.page == screen)
    #expect(wide.offsets(zoom: 1) == .init(x: 0...0, y: 0...0))
    #expect(wide.insets(zoom: 1) == .init(top: 0, left: 0, bottom: 0, right: 0))
  }

  @Test func atRestATallBoardScrollsByWhatItsCardCutsOff() {
    #expect(tall.page.height == 1020)
    #expect(tall.offsets(zoom: 1) == .init(x: 0...0, y: 0...220))
  }

  @Test func zoomedInABoardReachesBothSidesOfTheScreenAndIsCentredWhereItIsSmaller() {
    // Twice as large: 720 x 450 at (40, 240) in the page; the free height is 700 below the notch.
    #expect(wide.offsets(zoom: 2) == .init(x: 40...360, y: 55...55))
  }

  @Test func zoomedInABoardHigherThanTheScreenClearsTheNotchAndTheHomeIndicator() {
    // 1440 high at 240: its top stops under the notch and its bottom above the indicator.
    #expect(tall.offsets(zoom: 2) == .init(x: 40...360, y: 180...920))
  }

  @Test(arguments: [1, 1.5, 2, 5] as [CGFloat])
  func theInsetsAllowExactlyThoseOffsets(zoom: CGFloat) {
    for stage in [wide, tall] {
      let insets = stage.insets(zoom: zoom), offsets = stage.offsets(zoom: zoom)
      #expect(-insets.top == offsets.y.lowerBound && -insets.left == offsets.x.lowerBound)
      #expect(abs(stage.page.height * zoom - screen.height + insets.bottom - offsets.y.upperBound) < 0.001)
      #expect(abs(stage.page.width * zoom - screen.width + insets.right - offsets.x.upperBound) < 0.001)
    }
  }

  @Test func zoomingAtAPointKeepsWhatIsUnderIt() {
    // (200, 300) is 180 into the board and 180 down it; at twice the size that spot is at (400, 600).
    #expect(tall.offset(zooming: 1, to: 2, at: CGPoint(x: 200, y: 300), offset: .zero) == CGPoint(x: 200, y: 300))
  }

  @Test func zoomingAtACornerStopsAtTheEdgeOfTheBoard() {
    #expect(tall.offset(zooming: 1, to: 2, at: CGPoint(x: 20, y: 120), offset: .zero) == CGPoint(x: 40, y: 180))
  }
}
