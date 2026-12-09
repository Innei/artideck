import ArtideckKit
import Foundation
import UIKit

final class TableBlockView: UIView, KeptBlockView, UIScrollViewDelegate {
  private let meta = UILabel()
  private let metaIcon = KeptViews.symbol("tablecells", size: 11, color: DocumentPalette.textTertiary)
  private let toggle = UISegmentedControl(items: [
    String(localized: "document.table.list", bundle: .module),
    String(localized: "document.table.grid", bundle: .module),
  ])
  private let list = UIView()
  private let scroll = UIScrollView()
  private let fade = CAGradientLayer()
  private let fadeView = UIView()
  private let grid = CAShapeLayer()
  private let clip = UIView()
  private var labels: [UILabel] = []
  private var cards: [(card: UIView, title: UILabel, pairs: [(name: UILabel, value: UILabel)])] = []
  private var cells: [[TableCell]] = []
  private var rows = TableRows([])
  private var node: KeptSnapshot?
  private weak var state: BlockState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    meta.font = .scaled(13)
    meta.adjustsFontForContentSizeCategory = true
    meta.textColor = DocumentPalette.textTertiary
    toggle.accessibilityIdentifier = "document.table.layout"
    toggle.addAction(UIAction { [weak self] _ in self?.switchLayout() }, for: .valueChanged)
    scroll.showsHorizontalScrollIndicator = false
    scroll.alwaysBounceHorizontal = false
    scroll.delegate = self
    grid.fillColor = nil
    clip.clipsToBounds = true
    scroll.addSubview(clip)
    clip.layer.addSublayer(grid)
    fade.startPoint = CGPoint(x: 0, y: 0.5)
    fade.endPoint = CGPoint(x: 1, y: 0.5)
    fadeView.isUserInteractionEnabled = false
    fadeView.layer.addSublayer(fade)
    [meta, metaIcon, toggle, list, scroll, fadeView].forEach(addSubview)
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
    let (layout, cells) = resolve(node, width: width, state: state)
    let rows = TableRows(cells)
    guard rows.switchable else { return layout.height + KeptViews.margin * 2 }
    let body = state?.showsTable(node.key) == true ? layout.height : rows.listHeight(width: width)
    return KeptViews.margin * 2 + TableRows.bar + body
  }

  func show(_ node: KeptSnapshot, state: BlockState?) {
    self.node = node
    self.state = state
    cells = TableLayout.cells(of: node.fields)
    rows = TableRows(cells)
    labels.forEach { $0.removeFromSuperview() }
    labels = cells.flatMap { row in
      row.map { _ in
        let label = KeptViews.label()
        clip.addSubview(label)
        return label
      }
    }
    cards.forEach { $0.card.removeFromSuperview() }
    cards = rows.entries.map { entry in
      let card = UIView()
      card.backgroundColor = DocumentPalette.surface
      card.layer.cornerRadius = 12
      card.layer.cornerCurve = .continuous
      let title = KeptViews.label()
      title.attributedText = entry.title
      card.addSubview(title)
      let pairs = entry.pairs.map { pair in
        let name = KeptViews.label()
        name.attributedText = Self.tinted(pair.name)
        let value = KeptViews.label()
        value.attributedText = pair.value
        card.addSubview(name)
        card.addSubview(value)
        return (name, value)
      }
      list.addSubview(card)
      return (card, title, pairs)
    }
    meta.text = String(localized: "document.table.size \(rows.entries.count) \(rows.columns)", bundle: .module)
    let table = state?.showsTable(node.key) == true
    toggle.selectedSegmentIndex = table ? 1 : 0
    [meta, metaIcon, toggle].forEach { $0.isHidden = !rows.switchable }
    list.isHidden = !rows.switchable || table
    scroll.isHidden = rows.switchable && !table
    setNeedsLayout()
  }

  private static func tinted(_ text: NSAttributedString) -> NSAttributedString {
    let copy = NSMutableAttributedString(attributedString: text)
    copy.addAttribute(.foregroundColor, value: DocumentPalette.textSecondary, range: NSRange(location: 0, length: copy.length))
    return copy
  }

  private func switchLayout() {
    guard let node else { return }
    UISelectionFeedbackGenerator().selectionChanged()
    state?.setShowsTable(toggle.selectedSegmentIndex == 1, for: node.key)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let node, bounds.width > 0 else { return }
    let layout = Self.resolve(node, width: bounds.width, state: state).0
    var top = KeptViews.margin
    if rows.switchable {
      let size = toggle.sizeThatFits(CGSize(width: 200, height: 32))
      toggle.frame = CGRect(x: bounds.width - size.width, y: top + (TableRows.bar - 8 - size.height) / 2, width: size.width, height: size.height)
      metaIcon.frame = CGRect(x: 0, y: toggle.frame.minY, width: 16, height: size.height)
      meta.frame = CGRect(x: 20, y: toggle.frame.minY, width: toggle.frame.minX - 28, height: size.height)
      top += TableRows.bar
    }
    layoutList(top: top)
    scroll.frame = CGRect(x: 0, y: top, width: bounds.width, height: layout.height)
    layoutTable(layout)
    fadeView.frame = CGRect(x: bounds.width - 36, y: top, width: 36, height: layout.height)
    fade.frame = fadeView.bounds
    let background = DocumentPalette.background.resolvedColor(with: traitCollection)
    fade.colors = [background.withAlphaComponent(0).cgColor, background.cgColor]
    updateFade()
  }

  private func layoutList(top: CGFloat) {
    let width = bounds.width
    let inner = width - TableRows.padding * 2
    let nameWidth = TableRows.nameWidth(inner)
    var y: CGFloat = 0
    for (entry, views) in zip(rows.entries, cards) {
      let height = TableRows.entryHeight(entry, width: width)
      views.card.frame = CGRect(x: 0, y: y, width: width, height: height)
      let titleHeight = KeptViews.textHeight(entry.title, width: inner)
      views.title.frame = CGRect(x: TableRows.padding, y: TableRows.padding, width: inner, height: titleHeight)
      var pairY = TableRows.padding + titleHeight + TableRows.titleGap
      for (pair, labels) in zip(entry.pairs, views.pairs) {
        let pairHeight = TableRows.pairHeight(pair, inner: inner)
        labels.name.frame = CGRect(x: TableRows.padding, y: pairY, width: nameWidth, height: KeptViews.textHeight(pair.name, width: nameWidth))
        let valueX = TableRows.padding + nameWidth + TableRows.nameGap
        labels.value.frame = CGRect(x: valueX, y: pairY, width: width - TableRows.padding - valueX, height: pairHeight)
        pairY += pairHeight + TableRows.pairGap
      }
      y += height + TableRows.cardGap
    }
    list.frame = CGRect(x: 0, y: top, width: width, height: max(0, y - TableRows.cardGap))
  }

  private func layoutTable(_ layout: TableLayout) {
    grid.lineWidth = 1 / max(1, traitCollection.displayScale)
    clip.frame = CGRect(x: 0, y: 0, width: layout.width, height: layout.height)
    var index = 0
    var y: CGFloat = 0
    for (rowIndex, row) in cells.enumerated() {
      var x: CGFloat = 0
      for column in row.indices where column < layout.columns.count && rowIndex < layout.rows.count {
        let frame = CGRect(x: x, y: y, width: layout.columns[column], height: layout.rows[rowIndex])
        let lead = column == 0 ? 0 : TableLayout.padding
        labels[index].attributedText = cells[rowIndex][column].text
        labels[index].frame = CGRect(x: frame.minX + lead, y: frame.minY + TableLayout.padding, width: frame.width - lead - TableLayout.padding, height: frame.height - TableLayout.padding * 2)
        x += layout.columns[column]
        index += 1
      }
      y += layout.rows[rowIndex]
    }
    scroll.contentSize = CGSize(width: layout.width, height: layout.height)
    let path = UIBezierPath()
    var rowY: CGFloat = 0
    for row in layout.rows {
      rowY += row
      let lineY = min(rowY, layout.height - grid.lineWidth / 2)
      path.move(to: CGPoint(x: 0, y: lineY))
      path.addLine(to: CGPoint(x: layout.width, y: lineY))
    }
    grid.strokeColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    grid.path = path.cgPath
  }

  private func updateFade() {
    let overflow = scroll.contentSize.width - scroll.bounds.width
    fadeView.isHidden = scroll.isHidden || overflow <= 1 || scroll.contentOffset.x >= overflow - 1
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    updateFade()
  }
}
