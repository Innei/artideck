import ArtideckKit
import UIKit

final class FlowBranchSheet: UIViewController {
  struct Row {
    var exit: FlowExit
    var title: String
    var target: String
    var thumbnail: UIImage?
  }

  private let heading: String
  private let question: String?
  private let rows: [Row]
  private let onPick: (FlowExit) -> Void

  init(heading: String, question: String?, rows: [Row], onPick: @escaping (FlowExit) -> Void) {
    self.heading = heading
    self.question = question
    self.rows = rows
    self.onPick = onPick
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  static func present(_ sheet: FlowBranchSheet, from host: UIViewController) {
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
    view.accessibilityIdentifier = "artboard.flow.branch"
    let caption = UILabel()
    caption.text = heading
    caption.font = .scaled(13)
    caption.adjustsFontForContentSizeCategory = true
    caption.textColor = Palette.textSecondary
    caption.numberOfLines = 2
    let title = UILabel()
    title.text = question
    title.font = .scaled(20, .semibold)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = Palette.text
    title.numberOfLines = 0
    title.isHidden = question == nil
    let list = UIStackView(arrangedSubviews: [caption, title] + rows.map(row))
    list.axis = .vertical
    list.spacing = 10
    list.setCustomSpacing(4, after: caption)
    list.setCustomSpacing(18, after: question == nil ? caption : title)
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

  private func row(_ row: Row) -> UIView {
    let control = UIControl()
    control.backgroundColor = Palette.surface
    control.layer.cornerRadius = 14
    control.layer.cornerCurve = .continuous
    control.accessibilityIdentifier = "artboard.flow.branch.\(row.exit.edge)"
    control.isAccessibilityElement = true
    control.accessibilityTraits = .button
    control.accessibilityLabel = [row.title, row.target].joined(separator: ", ")
    let thumb = UIImageView()
    thumb.backgroundColor = Palette.background
    thumb.layer.cornerRadius = 8
    thumb.layer.cornerCurve = .continuous
    thumb.layer.borderWidth = 1
    thumb.layer.borderColor = Palette.separator.cgColor
    thumb.clipsToBounds = true
    if let image = row.thumbnail {
      thumb.image = image
      thumb.contentMode = .scaleAspectFill
    } else {
      thumb.image = UIImage(systemName: row.exit.isCondition ? "diamond" : "rectangle.portrait", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15))
      thumb.tintColor = Palette.textTertiary
      thumb.contentMode = .center
    }
    let label = UILabel()
    label.text = row.title
    label.font = .scaled(16, .semibold)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = Palette.text
    let target = UILabel()
    target.text = row.target
    target.font = .scaled(13)
    target.adjustsFontForContentSizeCategory = true
    target.textColor = Palette.textSecondary
    let text = UIStackView(arrangedSubviews: [label, target])
    text.axis = .vertical
    text.spacing = 2
    let chevron = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)))
    chevron.tintColor = Palette.textTertiary
    chevron.setContentHuggingPriority(.required, for: .horizontal)
    text.setContentHuggingPriority(.defaultLow, for: .horizontal)
    let line = UIStackView(arrangedSubviews: [thumb, text, chevron])
    line.alignment = .center
    line.spacing = 14
    line.isUserInteractionEnabled = false
    line.translatesAutoresizingMaskIntoConstraints = false
    control.addSubview(line)
    NSLayoutConstraint.activate([
      thumb.widthAnchor.constraint(equalToConstant: 44),
      thumb.heightAnchor.constraint(equalToConstant: 64),
      line.topAnchor.constraint(equalTo: control.topAnchor, constant: 10),
      line.bottomAnchor.constraint(equalTo: control.bottomAnchor, constant: -10),
      line.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 10),
      line.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -14),
    ])
    control.addAction(UIAction { [weak self] _ in
      guard let self else { return }
      let pick = onPick
      dismiss(animated: true) { pick(row.exit) }
    }, for: .touchUpInside)
    return control
  }
}
