import Lexical
import UIKit

enum DocumentPalette {
  static let text = dynamic(light: 0x0B0B0C, dark: 0xF4F4F5)
  static let textSecondary = dynamic(light: 0x5F5F66, dark: 0xA1A1A8)
  static let textTertiary = dynamic(light: 0x9A9AA1, dark: 0x6B6B72)
  static let surface = dynamic(light: 0xF4F4F6, dark: 0x161618)
  static let accent = dynamic(light: 0x0A64F0, dark: 0x3B82F6)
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
  static func make() -> Theme {
    let theme = Theme()
    theme.indentSize = 22
    theme.root = [
      .font: UIFont.systemFont(ofSize: 17),
      .foregroundColor: DocumentPalette.text,
      .lineHeight: 27.0,
    ]
    theme.paragraph = [.paragraphSpacingBefore: 12.0]
    theme.setValue(.heading, forSubtype: "h1", value: [
      .font: UIFont.systemFont(ofSize: 28, weight: .bold), .lineHeight: 34.0, .paragraphSpacingBefore: 10.0,
    ])
    theme.setValue(.heading, forSubtype: "h2", value: [
      .font: UIFont.systemFont(ofSize: 20, weight: .semibold), .lineHeight: 26.0, .paragraphSpacingBefore: 26.0,
    ])
    theme.setValue(.heading, forSubtype: "h3", value: [
      .font: UIFont.systemFont(ofSize: 17, weight: .semibold), .lineHeight: 24.0, .paragraphSpacingBefore: 20.0,
    ])
    for level in ["h4", "h5", "h6"] {
      theme.setValue(.heading, forSubtype: level, value: [
        .font: UIFont.systemFont(ofSize: 15, weight: .semibold), .lineHeight: 22.0, .paragraphSpacingBefore: 16.0,
      ])
    }
    theme.quote = [.foregroundColor: DocumentPalette.textSecondary, .paddingHead: 14.0]
    theme.link = [.foregroundColor: DocumentPalette.accent]
    theme.setValue(.text, forSubtype: TextNodeThemeSubtype.code, value: [
      .font: UIFont.monospacedSystemFont(ofSize: 15, weight: .regular),
      .backgroundColor: DocumentPalette.fill,
    ])
    theme.code = [.font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular), .lineHeight: 21.0]
    return theme
  }
}
