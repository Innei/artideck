import ArtideckKit
import UIKit

final class FlowMapSheet: UIViewController {
  private let rows: [FlowOutlineRow]
  private let current: String
  private let visited: Set<String>
  private let name: (String) -> String
  private let onPick: (String) -> Void

  init(rows: [FlowOutlineRow], current: String, visited: Set<String>, title: @escaping (String) -> String, onPick: @escaping (String) -> Void) {
    self.rows = rows
    self.current = current
    self.visited = visited
    name = title
    self.onPick = onPick
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  static func present(_ sheet: FlowMapSheet, from host: UIViewController) {
    sheet.modalPresentationStyle = .pageSheet
    if let controller = sheet.sheetPresentationController {
      controller.detents = [.medium(), .large()]
      controller.prefersGrabberVisible = true
    }
    host.present(sheet, animated: true)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    view.accessibilityIdentifier = "artboard.flow.map"
    let heading = UILabel()
    heading.text = String(localized: "artboard.flow.map")
    heading.font = .scaled(20, .semibold)
    heading.adjustsFontForContentSizeCategory = true
    heading.textColor = Palette.text
    let list = UIStackView(arrangedSubviews: [heading] + rows.filter { $0.kind != .branch(nil) }.map(line))
    list.axis = .vertical
    list.spacing = 2
    list.setCustomSpacing(14, after: heading)
    let scroll = UIScrollView()
    scroll.alwaysBounceVertical = true
    scroll.translatesAutoresizingMaskIntoConstraints = false
    list.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(scroll)
    scroll.addSubview(list)
    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: view.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      list.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 28),
      list.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
      list.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
      list.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
    ])
  }

  private func line(_ row: FlowOutlineRow) -> UIView {
    let label = UILabel()
    label.numberOfLines = 2
    var symbol: String?
    var target: String?
    switch row.kind {
    case .board(let board):
      label.text = name(board)
      label.font = .scaled(16, board == current ? .semibold : .regular)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = board == current ? Palette.accent : Palette.text
      symbol = board == current ? "location.fill" : visited.contains(board) ? "checkmark.circle.fill" : "circle"
      target = board
    case .condition(let condition):
      label.text = name(condition)
      label.font = .scaled(15, .medium)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = Palette.textSecondary
      symbol = "diamond"
    case .branch(let text):
      label.text = text
      label.font = .scaled(13, .semibold)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = Palette.textSecondary
      symbol = "arrow.turn.down.right"
    case .edge(let text):
      label.text = text
      label.font = .scaled(13)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = Palette.textTertiary
      symbol = "arrow.down"
    case .revisit(let node):
      label.text = String(localized: "artboard.flow.revisit \(name(node))")
      label.font = .scaled(14)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = Palette.textSecondary
      symbol = "arrow.uturn.up"
    }
    let icon = UIImageView(image: symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)) })
    icon.tintColor = label.textColor == Palette.accent ? Palette.accent : Palette.textTertiary
    icon.contentMode = .center
    let line = UIStackView(arrangedSubviews: [icon, label])
    line.spacing = 10
    line.alignment = .center
    line.isUserInteractionEnabled = false
    line.translatesAutoresizingMaskIntoConstraints = false
    let control = UIControl()
    control.addSubview(line)
    NSLayoutConstraint.activate([
      icon.widthAnchor.constraint(equalToConstant: 20),
      line.topAnchor.constraint(equalTo: control.topAnchor, constant: 7),
      line.bottomAnchor.constraint(equalTo: control.bottomAnchor, constant: -7),
      line.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: CGFloat(row.depth) * 20),
      line.trailingAnchor.constraint(lessThanOrEqualTo: control.trailingAnchor),
    ])
    if let target {
      control.accessibilityIdentifier = "artboard.flow.map.\(target)"
      control.isAccessibilityElement = true
      control.accessibilityLabel = label.text
      control.accessibilityTraits = target == current ? [.button, .selected] : .button
      control.addAction(UIAction { [weak self] _ in
        guard let self else { return }
        let pick = onPick
        dismiss(animated: true) { pick(target) }
      }, for: .touchUpInside)
    }
    return control
  }
}
