import Foundation
import UIKit

@MainActor
struct TableRows {
  struct Pair {
    let name: NSAttributedString
    let value: NSAttributedString
  }

  struct Entry {
    let title: NSAttributedString
    let pairs: [Pair]
  }

  static let bar: CGFloat = 40
  static let padding: CGFloat = 12
  static let cardGap: CGFloat = 8
  static let pairGap: CGFloat = 4
  static let titleGap: CGFloat = 6
  static let nameGap: CGFloat = 8

  let columns: Int
  let switchable: Bool
  let entries: [Entry]

  init(_ cells: [[TableCell]]) {
    columns = cells.map(\.count).max() ?? 0
    let head = cells.firstIndex { !$0.isEmpty && $0.allSatisfy(\.header) }
    let names = head.map { cells[$0].map { Self.restyle($0.text, weight: .regular) } } ?? []
    switchable = names.count >= 2
    guard let head, switchable else {
      entries = []
      return
    }
    entries = cells.enumerated().filter { $0.offset != head }.map { _, row in
      let pairs = row.indices.dropFirst().compactMap { index -> Pair? in
        guard index < names.count, !row[index].text.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return Pair(name: names[index], value: row[index].text)
      }
      return Entry(title: Self.restyle(row.first?.text ?? NSAttributedString(), weight: .semibold), pairs: pairs)
    }
  }

  static func nameWidth(_ inner: CGFloat) -> CGFloat {
    floor(inner * 0.34)
  }

  static func pairHeight(_ pair: Pair, inner: CGFloat) -> CGFloat {
    let name = nameWidth(inner)
    return max(KeptViews.textHeight(pair.name, width: name), KeptViews.textHeight(pair.value, width: inner - name - nameGap))
  }

  static func entryHeight(_ entry: Entry, width: CGFloat) -> CGFloat {
    let inner = width - padding * 2
    let pairs = entry.pairs.map { pairHeight($0, inner: inner) }
    let body = pairs.isEmpty ? 0 : titleGap + pairs.reduce(0, +) + pairGap * CGFloat(pairs.count - 1)
    return padding * 2 + KeptViews.textHeight(entry.title, width: inner) + body
  }

  func listHeight(width: CGFloat) -> CGFloat {
    guard !entries.isEmpty else { return 0 }
    return entries.map { Self.entryHeight($0, width: width) }.reduce(0, +) + Self.cardGap * CGFloat(entries.count - 1)
  }

  private static func restyle(_ text: NSAttributedString, weight: UIFont.Weight) -> NSAttributedString {
    let copy = NSMutableAttributedString(attributedString: text)
    copy.enumerateAttribute(.font, in: NSRange(location: 0, length: copy.length)) { value, range, _ in
      guard let font = value as? UIFont else { return }
      let descriptor = font.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
      copy.addAttribute(.font, value: UIFont(descriptor: descriptor, size: font.pointSize), range: range)
    }
    return copy
  }
}
