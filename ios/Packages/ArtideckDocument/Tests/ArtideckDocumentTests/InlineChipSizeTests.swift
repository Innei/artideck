import ArtideckKit
@testable import ArtideckDocument
import Testing
import UIKit

@MainActor
struct InlineChipSizeTests {
  private func ref(_ slug: String) -> KeptSnapshot {
    KeptSnapshot(key: "1", type: "ref", version: 1, fields: ["document": .string(slug), "to": .string("abc")], block: false)
  }

  @Test func aChipNeverOutgrowsTheLine() {
    let size = KeptViews.size(ref("a-very-long-reference-slug-that-cannot-fit-on-one-line"), width: 200, font: .systemFont(ofSize: 40), state: nil)
    #expect(size.width <= 200)
  }

  @Test func aShortChipKeepsItsNaturalWidth() {
    let font = UIFont.systemFont(ofSize: 17)
    let natural = KeptViews.size(ref("doc"), width: .greatestFiniteMagnitude, font: font, state: nil)
    #expect(KeptViews.size(ref("doc"), width: 300, font: font, state: nil) == natural)
  }
}
