@testable import ArtideckDocument
import Testing
import UIKit

@MainActor
struct InlineMathTests {
  private let font = UIFont.systemFont(ofSize: 17)

  private func math(_ equation: String) -> KeptSnapshot {
    KeptSnapshot(key: "1", type: "katex-inline", version: 1, fields: ["equation": .string(equation)], block: false)
  }

  private func sourceWidth(_ equation: String) -> CGFloat {
    (equation as NSString).size(withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 15, weight: .regular)]).width
  }

  @Test func anInlineFormulaIsTypesetRatherThanShownAsSource() {
    let equation = "\\frac{1}{2} + \\alpha"
    let size = KeptViews.size(math(equation), width: 300, font: font, state: nil)
    #expect(size.width < sourceWidth(equation) / 2)
  }

  @Test func aFormulaThatDoesNotParseFallsBackToItsSource() {
    let equation = "\\frac{1}{"
    let size = KeptViews.size(math(equation), width: 300, font: font, state: nil)
    #expect(size.width >= sourceWidth(equation))
  }
}
