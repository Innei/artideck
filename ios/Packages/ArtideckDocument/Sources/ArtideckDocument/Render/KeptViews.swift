import ArtideckKit
import Foundation
import UIKit

@MainActor
protocol KeptBlockView: UIView {
  init()
  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat
  func show(_ node: KeptSnapshot, state: BlockState?)
}

@MainActor
enum KeptViews {
  static let margin: CGFloat = 8

  static func blockView(for type: String) -> KeptBlockView.Type? {
    switch type {
    case "table": TableBlockView.self
    case "alert-quote": AlertBlockView.self
    case "details": DetailsBlockView.self
    case "steps": StepsBlockView.self
    case "footnote-section": FootnotesBlockView.self
    case "pending": PendingBlockView.self
    case "mermaid", "katex-block", "chart", "dynamic", "ref": WebBlockView.self
    default: nil
    }
  }

  static func make(_ node: KeptSnapshot) -> UIView {
    guard node.block else { return InlineChipView() }
    return blockView(for: node.type)?.init() ?? OpaqueBlockView()
  }

  static func decorate(_ view: UIView, _ node: KeptSnapshot, state: BlockState?) {
    if let block = view as? KeptBlockView {
      block.show(node, state: state)
    } else if let chip = view as? InlineChipView {
      chip.show(node, state: state)
    } else if let opaque = view as? OpaqueBlockView {
      opaque.show(BlockNames.name(for: node.type))
    }
    if node.block { LockBadge.update(view, locked: state?.editing == true) }
  }

  static func size(_ node: KeptSnapshot, width: CGFloat, font: UIFont, state: BlockState?) -> CGSize {
    guard node.block else {
      let chip = InlineChipView.size(node, font: font, state: state)
      return CGSize(width: min(chip.width, floor(width)), height: chip.height)
    }
    guard let type = blockView(for: node.type) else { return CGSize(width: width, height: 56) }
    return CGSize(width: width, height: ceil(type.height(node, width: width, state: state)))
  }

  static func textHeight(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
    guard text.length > 0, width > 0 else { return 0 }
    return ceil(text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
  }

  static func label(lines: Int = 0) -> UILabel {
    let label = UILabel()
    label.numberOfLines = lines
    return label
  }

  static func symbol(_ name: String, size: CGFloat, color: UIColor) -> UIImageView {
    let view = UIImageView(image: UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .semibold)))
    view.tintColor = color
    view.contentMode = .center
    return view
  }
}

final class TableBlockView: UIScrollView, KeptBlockView {
  private let grid = CAShapeLayer()
  private let clip = UIView()
  private var labels: [UILabel] = []
  private var backgrounds: [UIView] = []
  private var layout = TableLayout(columns: [], rows: [])
  private var cells: [[TableCell]] = []
  private var node: KeptSnapshot?
  private weak var state: BlockState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    showsHorizontalScrollIndicator = false
    alwaysBounceHorizontal = false
    grid.fillColor = nil
    clip.layer.cornerRadius = 8
    clip.layer.cornerCurve = .continuous
    clip.clipsToBounds = true
    addSubview(clip)
    clip.layer.addSublayer(grid)
  }

  required init?(coder: NSCoder) { nil }

  static func resolve(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> (TableLayout, [[TableCell]]) {
    let source = JSONValue.object(node.fields)
    if let cached = state?.tables[node.key], cached.width == width, cached.source == source { return (cached.layout, cached.cells) }
    let cells = TableLayout.cells(of: node.fields)
    let layout = TableLayout.measure(cells, available: width)
    state?.tables[node.key] = (width, source, layout, cells)
    return (layout, cells)
  }

  static func height(_ node: KeptSnapshot, width: CGFloat, state: BlockState?) -> CGFloat {
    resolve(node, width: width, state: state).0.height + KeptViews.margin * 2
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    self.node = node
    self.state = state
    cells = TableLayout.cells(of: node.fields)
    labels.forEach { $0.removeFromSuperview() }
    backgrounds.forEach { $0.removeFromSuperview() }
    labels = []
    backgrounds = []
    for row in cells {
      for cell in row {
        let background = UIView()
        background.backgroundColor = cell.header ? DocumentPalette.surface : .clear
        clip.insertSubview(background, at: 0)
        backgrounds.append(background)
        let label = KeptViews.label()
        label.attributedText = cell.text
        clip.addSubview(label)
        labels.append(label)
      }
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let node, bounds.width > 0 else { return }
    layout = Self.resolve(node, width: bounds.width, state: state).0
    grid.lineWidth = 1 / max(1, traitCollection.displayScale)
    let top = KeptViews.margin
    clip.frame = CGRect(x: 0, y: top, width: layout.width, height: layout.height)
    var index = 0
    var y: CGFloat = 0
    for (rowIndex, row) in cells.enumerated() {
      var x: CGFloat = 0
      for column in row.indices where column < layout.columns.count && rowIndex < layout.rows.count {
        let frame = CGRect(x: x, y: y, width: layout.columns[column], height: layout.rows[rowIndex])
        backgrounds[index].frame = frame
        labels[index].frame = frame.insetBy(dx: TableLayout.padding, dy: TableLayout.padding)
        x += layout.columns[column]
        index += 1
      }
      y += layout.rows[rowIndex]
    }
    contentSize = CGSize(width: layout.width, height: bounds.height)
    let path = UIBezierPath(roundedRect: clip.bounds.insetBy(dx: grid.lineWidth / 2, dy: grid.lineWidth / 2), cornerRadius: 8)
    var x: CGFloat = 0
    for column in layout.columns.dropLast() {
      x += column
      path.move(to: CGPoint(x: x, y: 0))
      path.addLine(to: CGPoint(x: x, y: layout.height))
    }
    var rowY: CGFloat = 0
    for row in layout.rows.dropLast() {
      rowY += row
      path.move(to: CGPoint(x: 0, y: rowY))
      path.addLine(to: CGPoint(x: layout.width, y: rowY))
    }
    grid.strokeColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    grid.path = path.cgPath
  }
}
