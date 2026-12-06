import Testing
@testable import ArtideckKit

struct TextScaleTests {
  @Test func eachSystemSizeScalesWithItsOwnTextStyle() {
    let sizes: [(Double, TextScale.Style)] = [
      (34, .largeTitle), (28, .title1), (22, .title2), (20, .title3), (17, .body),
      (16, .callout), (15, .subheadline), (13, .footnote), (12, .caption1), (11, .caption2),
    ]
    for (size, style) in sizes { #expect(TextScale.style(forPointSize: size) == style) }
  }

  @Test func sizesBetweenStylesScaleWithTheSmallerOne() {
    #expect(TextScale.style(forPointSize: 14) == .footnote)
    #expect(TextScale.style(forPointSize: 12.5) == .caption1)
    #expect(TextScale.style(forPointSize: 10) == .caption2)
    #expect(TextScale.style(forPointSize: 48) == .largeTitle)
  }
}
