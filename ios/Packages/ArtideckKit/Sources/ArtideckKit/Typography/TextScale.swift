import Foundation

public enum TextScale {
  public enum Style: Sendable, Equatable {
    case largeTitle, title1, title2, title3, body, callout, subheadline, footnote, caption1, caption2
  }

  public static func style(forPointSize size: CGFloat) -> Style {
    switch size {
    case 34...: .largeTitle
    case 28..<34: .title1
    case 22..<28: .title2
    case 20..<22: .title3
    case 17..<20: .body
    case 16..<17: .callout
    case 15..<16: .subheadline
    case 13..<15: .footnote
    case 12..<13: .caption1
    default: .caption2
    }
  }
}
