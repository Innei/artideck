import ArtideckKit
import UIKit

/// The boards of a verify group on one page, top to bottom, each whole in its own card; the page
/// scrolls when they are taller than the screen. A board opens alone from the button by its title.
final class BoardStackCell: UICollectionViewCell {
  static let identifier = "board-stack"

  @MainActor
  final class Slot {
    let board: String
    let header = UILabel()
    let alone = UIButton(type: .system)
    let card = UIView()
    let clip = BoardClip(radius: 12, card: Palette.background, screen: Palette.surface)

    init(board: String) {
      self.board = board
      header.font = .scaled(15, .semibold)
      header.adjustsFontForContentSizeCategory = true
      header.textColor = Palette.text
      alone.tintColor = Palette.textSecondary
      alone.setImage(UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: UIImage.SymbolConfiguration(font: .scaled(13, .semibold))), for: .normal)
      alone.accessibilityLabel = String(localized: "artboard.verify.alone")
      alone.accessibilityIdentifier = "artboard.verify.alone.\(board)"
      card.backgroundColor = Palette.background
      card.layer.cornerRadius = 12
      card.layer.cornerCurve = .continuous
      card.layer.shadowColor = UIColor.black.cgColor
      card.layer.shadowOpacity = 0.08
      card.layer.shadowRadius = 12
      card.layer.shadowOffset = CGSize(width: 0, height: 4)
    }
  }

  private let scroll = UIScrollView()
  /// Where the evidence was captured, under the last board.
  let note = UILabel()
  private(set) var slots: [Slot] = []
  private var sizes: [CGSize] = []
  private var insets = UIEdgeInsets.zero
  private var settledTop: CGFloat?
  var onAlone: ((String) -> Void)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    scroll.contentInsetAdjustmentBehavior = .never
    scroll.alwaysBounceVertical = true
    scroll.showsVerticalScrollIndicator = true
    scroll.accessibilityIdentifier = "artboard.verify.stack"
    note.font = .scaled(12)
    note.adjustsFontForContentSizeCategory = true
    note.textColor = Palette.textTertiary
    note.numberOfLines = 2
    note.textAlignment = .center
    scroll.addSubview(note)
    contentView.addSubview(scroll)
  }

  required init?(coder: NSCoder) { nil }

  /// Shows these boards, keeping the cards of those already shown.
  func show(boards: [String]) {
    guard boards != slots.map(\.board) else { return }
    slots.forEach { slot in [slot.header, slot.alone, slot.card, slot.clip].forEach { $0.removeFromSuperview() } }
    slots = boards.map { board in
      let slot = Slot(board: board)
      slot.alone.addAction(UIAction { [weak self] _ in self?.onAlone?(board) }, for: .primaryActionTriggered)
      [slot.header, slot.alone, slot.card, slot.clip].forEach(scroll.addSubview)
      return slot
    }
    settledTop = nil
    setNeedsLayout()
  }

  func slot(for board: String) -> Slot? { slots.first { $0.board == board } }

  func place(_ staged: any StagedBoard, on board: String) {
    slot(for: board)?.clip.show(staged)
    setNeedsLayout()
  }

  func endZoom() {
    slots.forEach { $0.clip.board?.endZoom() }
  }

  func layout(sizes: [CGSize], insets: UIEdgeInsets) {
    self.sizes = sizes
    self.insets = insets
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    // The page scrolls below the title bar, so no board slides under it.
    scroll.frame = bounds.inset(by: UIEdgeInsets(top: insets.top, left: 0, bottom: 0, right: 0))
    if scroll.contentInset.bottom != insets.bottom {
      scroll.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: insets.bottom, right: 0)
      scroll.verticalScrollIndicatorInsets = scroll.contentInset
    }
    let inset: CGFloat = 16
    let width = bounds.width - inset * 2
    var y: CGFloat = 8
    for (index, slot) in slots.enumerated() {
      slot.header.frame = CGRect(x: inset, y: y, width: width - 32, height: 24)
      slot.alone.frame = CGRect(x: bounds.width - inset - 32, y: y - 4, width: 32, height: 32)
      y += 32
      let size = sizes.indices.contains(index) ? sizes[index] : .zero
      let height = size.width > 0 ? (size.height * width / size.width).rounded() : width * 0.6
      let card = CGRect(x: inset, y: y, width: width, height: height)
      slot.card.frame = card
      slot.card.layer.shadowPath = UIBezierPath(roundedRect: slot.card.bounds, cornerRadius: 12).cgPath
      // Each board is the size of its card: the page scrolls, the board does not leave it.
      if width > 0, height > 0 { slot.clip.place(screen: card, card: card, boardSize: size, covered: .zero) }
      y += height + 28
    }
    if note.text?.isEmpty == false {
      note.frame = CGRect(x: inset, y: y - 12, width: width, height: note.sizeThatFits(CGSize(width: width, height: 60)).height)
      y = note.frame.maxY + 16
    }
    scroll.contentSize = CGSize(width: bounds.width, height: y)
    if settledTop != insets.top, bounds.height > 0 {
      settledTop = insets.top
      scroll.contentOffset = .zero
    }
  }
}
