import ArtideckKit
import UIKit

/// A table with a header row drawn as one small card a row: the first cell names the step, each other cell
/// sits on its own line behind its column's name, and the expectation gets a check when the claim matched.
@MainActor
enum VerifyStepCards {
  typealias Cell = (RichCell, CGFloat, UIFont.Weight, Bool) -> UIView

  static let shown = 3

  static func make(_ rows: [[RichCell]], matched: Bool, cell: Cell) -> UIView? {
    guard let head = rows.first, head.count >= 2, head.allSatisfy(\.header), rows.count >= 2 else { return nil }
    let labels = head.map { $0.blocks.map(plain).joined(separator: " ") }
    let cards = rows.dropFirst().map { card($0, labels: labels, matched: matched && head.count == 3, cell: cell) }
    let column = UIStackView(arrangedSubviews: cards)
    column.axis = .vertical
    column.spacing = 10
    column.accessibilityIdentifier = "verify.steps"
    guard cards.count > shown else { return column }
    let rest = cards.dropFirst(shown)
    rest.forEach { $0.isHidden = true }
    var config = UIButton.Configuration.plain()
    config.title = String(localized: "verify.steps.more \(rest.count)")
    config.baseForegroundColor = Palette.accent
    config.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 0, bottom: 0, trailing: 0)
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(14, .medium)
      return next
    }
    let more = UIButton(configuration: config)
    more.followsTextSize()
    more.contentHorizontalAlignment = .leading
    more.accessibilityIdentifier = "verify.steps.more"
    more.addAction(UIAction { [weak more] _ in
      rest.forEach { $0.isHidden = false }
      more?.isHidden = true
    }, for: .primaryActionTriggered)
    column.addArrangedSubview(more)
    return column
  }

  private static func card(_ row: [RichCell], labels: [String], matched: Bool, cell: Cell) -> UIView {
    let card = UIView()
    card.backgroundColor = Palette.background
    card.layer.cornerRadius = 14
    card.layer.cornerCurve = .continuous
    let column = UIStackView()
    column.axis = .vertical
    column.spacing = 8
    column.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(column)
    NSLayoutConstraint.activate([
      column.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
      column.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
      column.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
      column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
    ])
    if let first = row.first {
      let title = cell(first, 16, .semibold, false)
      column.addArrangedSubview(title)
      column.setCustomSpacing(12, after: title)
    }
    var names: [UILabel] = []
    for index in row.indices.dropFirst() {
      let name = UILabel()
      name.text = index < labels.count ? labels[index] : ""
      name.font = .scaled(14)
      name.adjustsFontForContentSizeCategory = true
      name.textColor = Palette.textTertiary
      name.setContentHuggingPriority(UILayoutPriority(700), for: .horizontal)
      name.setContentCompressionResistancePriority(.required, for: .horizontal)
      name.widthAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true
      names.append(name)
      let value = cell(row[index], 15, .regular, matched && index == row.count - 1)
      value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
      let line = UIStackView(arrangedSubviews: [name, value])
      line.spacing = 14
      line.alignment = .top
      column.addArrangedSubview(line)
    }
    // Every line of a card starts its value at the same place, behind the widest column name.
    for name in names.dropFirst() {
      let same = name.widthAnchor.constraint(equalTo: names[0].widthAnchor)
      same.priority = .defaultHigh
      same.isActive = true
    }
    return card
  }

  private static func plain(_ block: RichBlock) -> String {
    switch block {
    case .paragraph(let inlines), .heading(_, let inlines):
      inlines.map { inline -> String in
        switch inline {
        case .text(let value, _, _, _): value
        case .link(_, let children): plain(.paragraph(children))
        case .lineBreak: " "
        case .ref(let id): id
        }
      }.joined()
    default: ""
    }
  }
}
