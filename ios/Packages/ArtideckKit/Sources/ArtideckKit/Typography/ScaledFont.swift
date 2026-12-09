#if canImport(UIKit)
import UIKit

public enum TypeRange {
  public static let minimum = UIContentSizeCategory.extraSmall
  public static let maximum = UIContentSizeCategory.accessibilityLarge
  public static let chrome = UIContentSizeCategory.extraExtraExtraLarge

  public static func clamp(_ category: UIContentSizeCategory) -> UIContentSizeCategory {
    let known = category == .unspecified ? UIContentSizeCategory.large : category
    return min(max(known, minimum), maximum)
  }

  public static func traits(_ traits: UITraitCollection?) -> UITraitCollection {
    UITraitCollection(preferredContentSizeCategory: clamp((traits ?? .current).preferredContentSizeCategory))
  }
}

public enum FontDesign: Sendable {
  case standard, monospaced, digits
}

extension TextScale.Style {
  var textStyle: UIFont.TextStyle {
    switch self {
    case .largeTitle: .largeTitle
    case .title1: .title1
    case .title2: .title2
    case .title3: .title3
    case .body: .body
    case .callout: .callout
    case .subheadline: .subheadline
    case .footnote: .footnote
    case .caption1: .caption1
    case .caption2: .caption2
    }
  }
}

public extension UIFont {
  static func scaled(
    _ size: CGFloat, _ weight: UIFont.Weight = .regular, _ design: FontDesign = .standard, in traits: UITraitCollection? = nil
  ) -> UIFont {
    let base: UIFont = switch design {
    case .standard: .systemFont(ofSize: size, weight: weight)
    case .monospaced: .monospacedSystemFont(ofSize: size, weight: weight)
    case .digits: .monospacedDigitSystemFont(ofSize: size, weight: weight)
    }
    return UIFontMetrics(forTextStyle: TextScale.style(forPointSize: size).textStyle)
      .scaledFont(for: base, compatibleWith: TypeRange.traits(traits))
  }
}

public extension CGFloat {
  func scaled(withText size: CGFloat, in traits: UITraitCollection? = nil) -> CGFloat {
    UIFontMetrics(forTextStyle: TextScale.style(forPointSize: size).textStyle)
      .scaledValue(for: self, compatibleWith: TypeRange.traits(traits))
  }
}

public extension UIButton {
  func followsTextSize() {
    registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (button: UIButton, _) in
      button.setNeedsUpdateConfiguration()
    }
  }
}
#endif
