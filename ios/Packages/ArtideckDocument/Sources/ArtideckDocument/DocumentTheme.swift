import Lexical
import LexicalListPlugin
import ArtideckKit
import UIKit

enum DocumentPalette {
  static let background = dynamic(light: 0xFFFFFF, dark: 0x000000)
  static let text = dynamic(light: 0x0B0B0C, dark: 0xF4F4F5)
  static let textSecondary = dynamic(light: 0x5F5F66, dark: 0xA1A1A8)
  static let textTertiary = dynamic(light: 0x9A9AA1, dark: 0x6B6B72)
  static let surface = dynamic(light: 0xF4F4F6, dark: 0x161618)
  static let accent = dynamic(light: 0x0A64F0, dark: 0x3B82F6)
  static let commentMark = UIColor { traits in
    UIColor(red: 1, green: 204 / 255, blue: 0, alpha: traits.userInterfaceStyle == .dark ? 0.2 : 0.16)
  }
  static let commentUnderline = UIColor { traits in
    UIColor(red: 1, green: traits.userInterfaceStyle == .dark ? 214 / 255 : 184 / 255, blue: 10 / 255, alpha: 1)
  }
  static let fill = UIColor { traits in
    UIColor(red: 118 / 255, green: 118 / 255, blue: 128 / 255, alpha: traits.userInterfaceStyle == .dark ? 0.24 : 0.12)
  }

  private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
    UIColor { traits in
      let hex = traits.userInterfaceStyle == .dark ? dark : light
      return UIColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
      )
    }
  }
}

enum DocumentTheme {
  static func make(in traits: UITraitCollection? = nil) -> Theme {
    let theme = Theme()
    apply(to: theme, in: traits)
    return theme
  }

  static func apply(to theme: Theme, in traits: UITraitCollection?) {
    func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular, _ design: FontDesign = .standard) -> UIFont {
      .scaled(size, weight, design, in: traits)
    }
    func line(_ height: Double, _ size: CGFloat) -> Double {
      Double(CGFloat(height).scaled(withText: size, in: traits))
    }
    theme.indentSize = 22
    theme.root = [
      .font: font(17),
      .foregroundColor: DocumentPalette.text,
      .lineHeight: line(27, 17),
    ]
    theme.paragraph = [.paragraphSpacingBefore: 12.0]
    theme.setValue(.heading, forSubtype: "h1", value: [
      .font: font(28, .bold), .lineHeight: line(34, 28), .paragraphSpacingBefore: 10.0,
    ])
    theme.setValue(.heading, forSubtype: "h2", value: [
      .font: font(20, .bold), .lineHeight: line(26, 20), .paragraphSpacingBefore: 26.0,
    ])
    theme.setValue(.heading, forSubtype: "h3", value: [
      .font: font(17, .semibold), .lineHeight: line(24, 17), .paragraphSpacingBefore: 18.0,
    ])
    for level in ["h4", "h5", "h6"] {
      theme.setValue(.heading, forSubtype: level, value: [
        .font: font(15, .semibold), .lineHeight: line(22, 15), .paragraphSpacingBefore: 14.0,
        .foregroundColor: DocumentPalette.textSecondary,
      ])
    }
    // QuoteNode always indents one level (indentSize 22); this pulls its text back to 14 from the bar.
    theme.quote = [
      .foregroundColor: DocumentPalette.textSecondary,
      .paddingHead: 14.0 - theme.indentSize,
      .quoteCustomDrawing: QuoteCustomDrawingAttributes(
        barColor: DocumentPalette.textTertiary.withAlphaComponent(0.5), barWidth: 3, rounded: true, barInsets: UIEdgeInsets(top: 14, left: 0, bottom: 2, right: 0)),
    ]
    theme.setValue(ListItemThemeSubtype.nodeType, forSubtype: ListItemThemeSubtype.marker, value: [.foregroundColor: DocumentPalette.textTertiary])
    theme.setValue(ListItemThemeSubtype.nodeType, forSubtype: ListItemThemeSubtype.checkbox, value: [.foregroundColor: DocumentPalette.accent])
    theme.setValue(ListItemThemeSubtype.nodeType, forSubtype: ListItemThemeSubtype.checked, value: [
      .foregroundColor: DocumentPalette.textSecondary,
      .strikethroughStyle: NSUnderlineStyle.single.rawValue,
      .strikethroughColor: DocumentPalette.textTertiary,
    ])
    theme.link = [.foregroundColor: DocumentPalette.accent]
    theme.setValue(.text, forSubtype: TextNodeThemeSubtype.code, value: [
      .font: font(15, .regular, .monospaced),
      .inlineCodeBackgroundColor: DocumentPalette.fill,
    ])
    theme.code = [.font: font(14, .regular, .monospaced), .lineHeight: line(21, 14)]
  }
}
