import ArtideckKit
import UIKit

final class RangeRow: UIStackView {
  private let slider = UISlider()
  private let readout = UILabel()
  private let control: TweakControl
  private let changed: (Double) -> Void

  init(control: TweakControl, value: Double, changed: @escaping (Double) -> Void) {
    self.control = control
    self.changed = changed
    super.init(frame: .zero)
    spacing = 12
    alignment = .center
    slider.minimumValue = Float(control.min ?? 0)
    slider.maximumValue = Float(control.max ?? 1)
    slider.value = Float(value)
    readout.font = .scaled(15, .regular, .digits)
    readout.adjustsFontForContentSizeCategory = true
    readout.textColor = Palette.textSecondary
    readout.setContentHuggingPriority(.required, for: .horizontal)
    readout.text = Self.format(value)
    slider.addAction(UIAction { [weak self] _ in self?.slid() }, for: .valueChanged)
    addArrangedSubview(slider)
    addArrangedSubview(readout)
  }

  required init(coder: NSCoder) { fatalError() }

  private func slid() {
    let min = control.min ?? 0
    let step = control.step ?? 1
    let snapped = Swift.min(control.max ?? .infinity, min + ((Double(slider.value) - min) / step).rounded() * step)
    let tidy = (snapped * 1e6).rounded() / 1e6
    readout.text = Self.format(tidy)
    changed(tidy)
  }

  static func format(_ value: Double) -> String {
    value.rounded() == value ? String(Int64(value)) : String(format: "%g", value)
  }
}

final class NumberRow: UIStackView {
  private let stepper = UIStepper()
  private let readout = UILabel()

  init(control: TweakControl, value: Double, changed: @escaping (Double) -> Void) {
    super.init(frame: .zero)
    spacing = 12
    alignment = .center
    stepper.minimumValue = control.min ?? -1e9
    stepper.maximumValue = control.max ?? 1e9
    stepper.stepValue = control.step ?? 1
    stepper.value = value
    readout.font = .scaled(15, .regular, .digits)
    readout.adjustsFontForContentSizeCategory = true
    readout.text = RangeRow.format(value)
    stepper.addAction(UIAction { [weak self] _ in
      guard let self else { return }
      readout.text = RangeRow.format(stepper.value)
      changed(stepper.value)
    }, for: .valueChanged)
    addArrangedSubview(readout)
    addArrangedSubview(stepper)
  }

  required init(coder: NSCoder) { fatalError() }
}

final class ColorRow: UIStackView {
  private let well = UIColorWell()
  private var swatches: [(button: UIButton, value: String)] = []
  private let changed: (String) -> Void

  init(control: TweakControl, value: String, changed: @escaping (String) -> Void) {
    self.changed = changed
    super.init(frame: .zero)
    spacing = 10
    alignment = .center
    for option in control.options ?? [] {
      let button = UIButton(type: .custom)
      button.backgroundColor = Self.color(option.value)
      button.layer.cornerRadius = 14
      button.accessibilityLabel = option.label
      button.widthAnchor.constraint(equalToConstant: 28).isActive = true
      button.heightAnchor.constraint(equalToConstant: 28).isActive = true
      button.addAction(UIAction { [weak self] _ in self?.pick(option.value) }, for: .primaryActionTriggered)
      swatches.append((button, option.value))
      addArrangedSubview(button)
    }
    if swatches.isEmpty {
      well.supportsAlpha = false
      well.selectedColor = Self.color(value)
      well.addAction(UIAction { [weak self] _ in
        guard let self, let color = well.selectedColor else { return }
        self.changed(Self.hex(color))
      }, for: .valueChanged)
      addArrangedSubview(well)
    }
    mark(value)
  }

  required init(coder: NSCoder) { fatalError() }

  private func pick(_ value: String) {
    mark(value)
    changed(value)
  }

  private func mark(_ value: String) {
    for swatch in swatches {
      let on = swatch.value.caseInsensitiveCompare(value) == .orderedSame
      swatch.button.layer.borderWidth = on ? 3 : 0.5
      swatch.button.layer.borderColor = (on ? Palette.accent : Palette.separator).cgColor
      swatch.button.accessibilityTraits = on ? [.button, .selected] : .button
    }
  }

  static func color(_ hex: String) -> UIColor {
    let value = UInt32(hex.dropFirst(), radix: 16) ?? 0
    return UIColor(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255, blue: CGFloat(value & 0xFF) / 255, alpha: 1)
  }

  static func hex(_ color: UIColor) -> String {
    var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
    color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    let channel = { (value: CGFloat) in Int((min(1, max(0, value)) * 255).rounded()) }
    return String(format: "#%02x%02x%02x", channel(red), channel(green), channel(blue))
  }
}
