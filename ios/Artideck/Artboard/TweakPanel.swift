import ArtideckKit
import UIKit

final class TweakPanel: UITableViewController {
  private let schema: TweakSchema
  private var values: [String: TweakValue]
  private let onChange: ([String: TweakValue]) -> [String: TweakValue]?
  private let onReset: () -> [String: TweakValue]
  private let sections: [(title: String?, controls: [TweakControl])]

  init(schema: TweakSchema, values: [String: TweakValue], onChange: @escaping ([String: TweakValue]) -> [String: TweakValue]?, onReset: @escaping () -> [String: TweakValue]) {
    self.schema = schema
    self.values = values
    self.onChange = onChange
    self.onReset = onReset
    var grouped: [(title: String?, controls: [TweakControl])] = []
    for control in schema.controls {
      if let index = grouped.firstIndex(where: { $0.title == control.section }) {
        grouped[index].controls.append(control)
      } else {
        grouped.append((control.section, [control]))
      }
    }
    sections = grouped
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) { nil }

  private static let fit = UISheetPresentationController.Detent.Identifier("artboard.tweaks.fit")
  private var fittedHeight: CGFloat?

  static func present(_ panel: TweakPanel, from host: UIViewController) {
    let navigation = UINavigationController(rootViewController: panel)
    if let presentation = navigation.sheetPresentationController {
      let fitted = UISheetPresentationController.Detent.custom(identifier: fit) { [weak panel] context in
        min(panel?.fittedHeight ?? context.maximumDetentValue / 2, context.maximumDetentValue / 2)
      }
      presentation.detents = [fitted, .medium(), .large()]
      presentation.selectedDetentIdentifier = fit
      presentation.largestUndimmedDetentIdentifier = .medium
      presentation.prefersGrabberVisible = true
      presentation.prefersScrollingExpandsWhenScrolledToEdge = false
    }
    host.present(navigation, animated: true)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    navigationItem.title = String(localized: "artboard.tweaks")
    navigationItem.subtitle = String(localized: "artboard.tweaks.note")
    navigationItem.leftBarButtonItem = UIBarButtonItem(title: String(localized: "artboard.tweaks.reset"), primaryAction: UIAction { [weak self] _ in
      guard let self else { return }
      values = onReset()
      tableView.reloadData()
    })
    navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    navigationItem.rightBarButtonItem?.accessibilityIdentifier = "artboard.tweaks.close"
    tableView.accessibilityIdentifier = "artboard.tweaks"
    tableView.keyboardDismissMode = .interactive
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let height = ceil(tableView.contentSize.height + tableView.adjustedContentInset.top)
    guard tableView.contentSize.height > 0, height != fittedHeight else { return }
    fittedHeight = height
    navigationController?.sheetPresentationController?.animateChanges {
      navigationController?.sheetPresentationController?.invalidateDetents()
    }
  }

  override func numberOfSections(in tableView: UITableView) -> Int { sections.count }
  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].title }
  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].controls.count }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let control = sections[indexPath.section].controls[indexPath.row]
    let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
    cell.selectionStyle = .none
    let label = UILabel()
    label.text = control.label
    label.font = .scaled(15)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = Palette.text
    label.setContentHuggingPriority(.required, for: .horizontal)
    let field = view(for: control)
    field.accessibilityIdentifier = "artboard.tweak.\(control.key)"
    let stack: UIStackView
    if control.type == .range || control.type == .text || (control.options?.count ?? 0) > 4 && control.type == .color {
      stack = UIStackView(arrangedSubviews: [label, field])
      stack.axis = .vertical
      stack.spacing = 8
    } else {
      stack = UIStackView(arrangedSubviews: [label, UIView(), field])
      stack.alignment = .center
      stack.spacing = 12
    }
    stack.translatesAutoresizingMaskIntoConstraints = false
    cell.contentView.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 10),
      stack.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -10),
      stack.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
    ])
    return cell
  }

  private func value(_ control: TweakControl) -> TweakValue { values[control.key] ?? control.defaultValue }

  private func set(_ control: TweakControl, _ value: TweakValue) {
    var next = values
    next[control.key] = value
    guard let accepted = onChange(next) else { return }
    values = accepted
  }

  private func view(for control: TweakControl) -> UIView {
    switch control.type {
    case .boolean:
      let toggle = UISwitch()
      if case .bool(let on) = value(control) { toggle.isOn = on }
      toggle.addAction(UIAction { [weak self, weak toggle] _ in self?.set(control, .bool(toggle?.isOn ?? false)) }, for: .valueChanged)
      return toggle
    case .range:
      return RangeRow(control: control, value: number(value(control))) { [weak self] next in self?.set(control, .number(next)) }
    case .number:
      return NumberRow(control: control, value: number(value(control))) { [weak self] next in self?.set(control, .number(next)) }
    case .choice:
      return choices(control)
    case .color:
      return ColorRow(control: control, value: string(value(control))) { [weak self] next in self?.set(control, .string(next)) }
    case .text:
      let field = UITextField()
      field.borderStyle = .roundedRect
      field.text = string(value(control))
      field.addAction(UIAction { [weak self, weak field] _ in self?.set(control, .string(field?.text ?? "")) }, for: .editingChanged)
      return field
    }
  }

  private func choices(_ control: TweakControl) -> UIView {
    let options = control.options ?? []
    let selected = string(value(control))
    if options.count <= 4 {
      let segments = UISegmentedControl(items: options.map(\.label))
      segments.selectedSegmentIndex = options.firstIndex { $0.value == selected } ?? UISegmentedControl.noSegment
      segments.addAction(UIAction { [weak self, weak segments] _ in
        guard let index = segments?.selectedSegmentIndex, options.indices.contains(index) else { return }
        self?.set(control, .string(options[index].value))
      }, for: .valueChanged)
      return segments
    }
    let button = UIButton(configuration: .gray())
    button.showsMenuAsPrimaryAction = true
    button.changesSelectionAsPrimaryAction = true
    button.menu = UIMenu(children: options.map { option in
      UIAction(title: option.label, state: option.value == selected ? .on : .off) { [weak self] _ in self?.set(control, .string(option.value)) }
    })
    return button
  }

  private func number(_ value: TweakValue) -> Double {
    if case .number(let number) = value { return number }
    return 0
  }

  private func string(_ value: TweakValue) -> String {
    if case .string(let text) = value { return text }
    return ""
  }
}
