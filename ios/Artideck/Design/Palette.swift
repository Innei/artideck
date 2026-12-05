import UIKit

enum Palette {
  static let background = dynamic(light: 0xFFFFFF, dark: 0x000000)
  static let surface = dynamic(light: 0xF4F4F6, dark: 0x161618)
  static let text = dynamic(light: 0x0B0B0C, dark: 0xF4F4F5)
  static let textSecondary = dynamic(light: 0x5F5F66, dark: 0xA1A1A8)
  static let textTertiary = dynamic(light: 0x9A9AA1, dark: 0x6B6B72)
  static let accent = dynamic(light: 0x0A64F0, dark: 0x3B82F6)
  static let live = dynamic(light: 0x16A34A, dark: 0x22C55E)
  static let separator = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 84 / 255, green: 84 / 255, blue: 88 / 255, alpha: 0.5)
      : UIColor(red: 60 / 255, green: 60 / 255, blue: 67 / 255, alpha: 0.16)
  }

  private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
    UIColor { traits in rgb(traits.userInterfaceStyle == .dark ? dark : light) }
  }

  private static func rgb(_ hex: UInt32) -> UIColor {
    UIColor(
      red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1
    )
  }
}
