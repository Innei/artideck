@testable import ArtideckDocument
import Foundation
import Testing
import UIKit

struct TableLayoutTests {
  private func cell(_ text: String) -> TableCell {
    TableCell(text: NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 15)]), header: false)
  }

  @Test func aNarrowTableStretchesItsColumnsToTheAvailableWidth() {
    let layout = TableLayout.measure([[cell("a"), cell("b")], [cell("c"), cell("d")]], available: 340)
    #expect(abs(layout.width - 340) < 0.5)
    #expect(layout.columns[0] == layout.columns[1])
  }

  @Test func aWideTableKeepsColumnsBetweenTheirBoundsAndScrolls() {
    let long = String(repeating: "word ", count: 40)
    let layout = TableLayout.measure([Array(repeating: cell(long), count: 6)], available: 340)
    #expect(layout.width > 340)
    #expect(layout.columns.allSatisfy { $0 >= TableLayout.minColumn && $0 <= TableLayout.maxColumn })
  }

  @Test func aRowIsAsTallAsItsTallestWrappedCell() {
    let long = String(repeating: "word ", count: 40)
    let layout = TableLayout.measure([[cell("short"), cell("short")], [cell("short"), cell(long)]], available: 340)
    #expect(layout.rows[1] > layout.rows[0] * 2)
  }

  @Test func aRaggedRowStillGetsAColumnForEveryCell() {
    let layout = TableLayout.measure([[cell("a")], [cell("b"), cell("c"), cell("d")]], available: 340)
    #expect(layout.columns.count == 3)
    #expect(layout.rows.count == 2)
  }
}
