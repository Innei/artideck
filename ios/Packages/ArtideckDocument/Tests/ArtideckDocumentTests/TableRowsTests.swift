@testable import ArtideckDocument
import Foundation
import Testing
import UIKit

@MainActor
struct TableRowsTests {
  private func cell(_ text: String, header: Bool = false) -> TableCell {
    TableCell(text: NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 15)]), header: header)
  }

  private var nodes: [[TableCell]] {
    [
      [cell("Node", header: true), cell("Kind", header: true), cell("Inline", header: true)],
      [cell("ask"), cell("question"), cell("yes")],
      [cell("mermaid"), cell(""), cell("no")],
    ]
  }

  @Test func aTableWithAHeaderRowAndTwoColumnsCanShowAsAList() {
    let rows = TableRows(nodes)
    #expect(rows.switchable)
    #expect(rows.columns == 3)
    #expect(rows.entries.count == 2)
  }

  @Test func eachEntryIsTitledByItsFirstCellAndPairsTheRestWithTheirColumnNames() {
    let entry = TableRows(nodes).entries[0]
    #expect(entry.title.string == "ask")
    #expect(entry.pairs.map { $0.name.string } == ["Kind", "Inline"])
    #expect(entry.pairs.map { $0.value.string } == ["question", "yes"])
  }

  @Test func anEmptyCellLeavesItsPairOut() {
    #expect(TableRows(nodes).entries[1].pairs.map { $0.name.string } == ["Inline"])
  }

  @Test func aTableWithoutAHeaderRowStaysATable() {
    #expect(!TableRows([[cell("a"), cell("b")], [cell("c"), cell("d")]]).switchable)
  }

  @Test func aSingleColumnStaysATable() {
    #expect(!TableRows([[cell("Name", header: true)], [cell("a")]]).switchable)
  }

  @Test func theListHeightGrowsWithEveryEntry() {
    let rows = TableRows(nodes)
    let two = rows.listHeight(width: 340)
    var three = nodes
    three.append([cell("table"), cell("table"), cell("no")])
    #expect(TableRows(three).listHeight(width: 340) > two)
    #expect(two > 0)
  }
}
