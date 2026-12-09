import ArtideckKit
import Foundation
import UIKit

struct TableCell {
  let text: NSAttributedString
  let header: Bool
}

struct TableLayout: Equatable {
  static let padding: CGFloat = 10
  static let minColumn: CGFloat = 72
  static let maxColumn: CGFloat = 260

  let columns: [CGFloat]
  let rows: [CGFloat]

  var width: CGFloat { columns.reduce(0, +) }
  var height: CGFloat { rows.reduce(0, +) }

  static func cells(of table: [String: JSONValue]) -> [[TableCell]] {
    (table["children"]?.array ?? []).map { row in
      (row["children"]?.array ?? []).map { cell in
        let header = (cell["headerState"]?.number ?? 0) != 0
        var style = TextStyle()
        if header {
          style.weight = .semibold
          style.size = 13
          style.color = DocumentPalette.textSecondary
        }
        return TableCell(text: RichText.blocks(cell["children"]?.array ?? [], style: style), header: header)
      }
    }
  }

  static func measure(_ cells: [[TableCell]], available: CGFloat) -> TableLayout {
    let count = cells.map(\.count).max() ?? 0
    guard count > 0 else { return TableLayout(columns: [], rows: []) }
    var natural = Array(repeating: minColumn, count: count)
    for row in cells {
      for (column, cell) in row.enumerated() {
        let line = cell.text.boundingRect(with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil)
        natural[column] = max(natural[column], min(maxColumn, ceil(line.width) + padding * 2))
      }
    }
    let total = natural.reduce(0, +)
    let columns = total < available ? natural.map { $0 * available / total } : natural
    let rows = cells.map { row in
      row.enumerated().reduce(CGFloat(0)) { tallest, entry in
        let width = columns[entry.offset] - padding * 2
        let box = entry.element.text.boundingRect(with: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return max(tallest, ceil(box.height) + padding * 2)
      }
    }
    return TableLayout(columns: columns, rows: rows)
  }
}
