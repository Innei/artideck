@testable import ArtideckKit
import Testing

struct OverviewLayoutTests {
  private let bounds = CanvasBounds(minX: 0, minY: 0, maxX: 0, maxY: 0)
  private let landscape: (Double, Double) = (1280, 800)

  private func round(_ title: String, _ groups: [(String, [String])]) -> PhoneRound {
    PhoneRound(id: title, title: title, questions: groups.map { Question(id: $0.0, title: $0.0, boards: $0.1, bounds: bounds) })
  }

  @Test func stacksGroupsUnderTheRoundTitleWithBoardsInARow() {
    let rounds = [round("第 2 轮", [("layout", ["a", "b", "c"]), ("cards", ["d", "e"])])]
    let sizes = Dictionary(uniqueKeysWithValues: ["a", "b", "c", "d", "e"].map { ($0, landscape) })
    let layout = OverviewLayout.make(rounds, sizes: sizes, width: 402)
    let section = try! #require(layout.sections.first)
    #expect(section.label == BoardRect(x: 20, y: 22, w: 362, h: 24))
    let first = section.groups[0]
    #expect(first.label.y == 64)
    #expect(first.frame == BoardRect(x: 14, y: 84, w: 374, h: 110.75))
    #expect(first.boards.map(\.rect.x) == [24, 146, 268])
    #expect(first.boards[0].rect == BoardRect(x: 24, y: 104, w: 110, h: 68.75))
    let second = section.groups[1]
    #expect(second.label.y == 84 + 110.75 + 22)
    #expect(second.frame.w == 252)
  }

  @Test func wrapsAGroupIntoRowsOfThreeAndSizesRowsByTheirTallestBoard() {
    let rounds = [round("r", [("many", ["a", "b", "c", "phone"])])]
    var sizes = Dictionary(uniqueKeysWithValues: ["a", "b", "c"].map { ($0, landscape) })
    sizes["phone"] = (402, 874)
    let group = OverviewLayout.make(rounds, sizes: sizes, width: 402).sections[0].groups[0]
    let phone = group.boards[3].rect
    #expect(phone.x == 24)
    #expect(phone.y == 104 + 68.75 + 12)
    #expect(abs(phone.h - 110.0 * 874 / 402) < 0.0001)
    #expect(group.frame.y + group.frame.h == phone.y + phone.h + 22)
  }

  @Test func startsTheNextRoundBelowTheLastGroup() {
    let rounds = [round("one", [("g1", ["a"])]), round("two", [("g2", ["b"])])]
    let sizes = ["a": landscape, "b": landscape]
    let layout = OverviewLayout.make(rounds, sizes: sizes, width: 402)
    let last = layout.sections[0].groups[0].frame
    #expect(layout.sections[1].label.y == last.y + last.h + 40)
    #expect(layout.height == layout.sections[1].groups[0].frame.y + layout.sections[1].groups[0].frame.h + 40)
  }
}
