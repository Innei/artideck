import ArtideckKit
import UIKit

final class BoardPageCell: UICollectionViewCell {
  static let identifier = "board-page"
  let header = UILabel()
  let card = UIView()
  let clip = BoardClip(radius: 12, card: Palette.background, screen: Palette.surface)
  let play = UIButton(type: .system)
  /// On a board of a verify group seen one at a time: puts the group back on one page.
  let together = UIButton(type: .system)
  var board: String?
  var onPlay: (() -> Void)?
  var onTogether: (() -> Void)?
  private var boardSize = CGSize.zero
  private var insets = UIEdgeInsets.zero
  private var covered = UIEdgeInsets.zero

  override init(frame: CGRect) {
    super.init(frame: frame)
    header.font = .scaled(15, .semibold)
    header.adjustsFontForContentSizeCategory = true
    header.textColor = Palette.text
    card.backgroundColor = Palette.background
    card.layer.cornerRadius = 12
    card.layer.cornerCurve = .continuous
    card.layer.shadowColor = UIColor.black.cgColor
    card.layer.shadowOpacity = 0.08
    card.layer.shadowRadius = 12
    card.layer.shadowOffset = CGSize(width: 0, height: 4)
    play.isHidden = true
    play.addAction(UIAction { [weak self] _ in self?.onPlay?() }, for: .primaryActionTriggered)
    together.isHidden = true
    together.tintColor = Palette.textSecondary
    together.setImage(UIImage(systemName: "rectangle.stack", withConfiguration: UIImage.SymbolConfiguration(font: .scaled(13, .semibold))), for: .normal)
    together.accessibilityLabel = String(localized: "artboard.verify.together")
    together.accessibilityIdentifier = "artboard.verify.together"
    together.addAction(UIAction { [weak self] _ in self?.onTogether?() }, for: .primaryActionTriggered)
    contentView.addSubview(header)
    contentView.addSubview(play)
    contentView.addSubview(together)
    contentView.addSubview(card)
    contentView.addSubview(clip)
  }

  required init?(coder: NSCoder) { nil }

  override func prepareForReuse() {
    super.prepareForReuse()
    showPlay(nil)
    showTogether(nil)
  }

  func showTogether(_ action: (() -> Void)?) {
    together.isHidden = action == nil
    onTogether = action
    setNeedsLayout()
  }

  func showPlay(_ playing: Bool?) {
    play.isHidden = playing == nil
    if playing == nil { onPlay = nil }
    let on = playing == true
    play.setImage(UIImage(systemName: on ? "play.fill" : "play", withConfiguration: UIImage.SymbolConfiguration(font: .scaled(13, .semibold))), for: .normal)
    play.accessibilityTraits = on ? [.button, .selected] : .button
    play.tintColor = on ? Palette.accent : Palette.textSecondary
    play.accessibilityLabel = String(localized: on ? "artboard.board.stop" : "artboard.board.play")
    play.accessibilityIdentifier = board.map { "artboard.play.\($0)" }
    setNeedsLayout()
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    if !play.isHidden, !clip.isOpen, play.frame.contains(point) { return play }
    if !together.isHidden, !clip.isOpen, together.frame.contains(point) { return together }
    return super.hitTest(point, with: event)
  }

  func place(_ board: any StagedBoard) {
    clip.show(board)
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    place()
  }

  func layout(boardSize: CGSize, insets: UIEdgeInsets, covered: UIEdgeInsets) {
    self.boardSize = boardSize
    self.insets = insets
    self.covered = covered
    place()
  }

  private func place() {
    let inset: CGFloat = 16
    let buttons = [play, together].filter { !$0.isHidden }
    header.frame = CGRect(x: inset, y: insets.top + 8, width: bounds.width - inset * 2 - CGFloat(buttons.count) * 32, height: 24)
    for (offset, button) in buttons.enumerated() {
      button.frame = CGRect(x: bounds.width - inset - 32 * CGFloat(offset + 1), y: insets.top + 4, width: 32, height: 32)
    }
    let width = bounds.width - inset * 2
    let available = max(0, bounds.height - insets.top - 44 - insets.bottom)
    let scaled = boardSize.width > 0 ? boardSize.height * width / boardSize.width : available
    card.frame = CGRect(x: inset, y: insets.top + 40, width: width, height: min(available, scaled))
    card.layer.shadowPath = UIBezierPath(roundedRect: card.bounds, cornerRadius: 12).cgPath
    guard card.bounds.width > 0, card.bounds.height > 0 else { return }
    clip.place(screen: bounds, card: card.frame, boardSize: boardSize, covered: covered)
  }
}

final class PagerView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
  private(set) var pages: [PagerPage] = []
  private(set) var index = 0
  /// What the bars above and below the card take, and what the screen itself covers.
  private var insets = UIEdgeInsets.zero
  private var covered = UIEdgeInsets.zero
  var onPage: ((Int) -> Void)?
  var configure: ((BoardPageCell, PagerPage) -> Void)?
  var configureStack: ((BoardStackCell, PagerPage) -> Void)?
  var boardSize: ((String) -> CGSize)?
  private let collection: UICollectionView

  override init(frame: CGRect) {
    let layout = UICollectionViewFlowLayout()
    layout.scrollDirection = .horizontal
    layout.minimumLineSpacing = 0
    layout.minimumInteritemSpacing = 0
    collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    super.init(frame: frame)
    collection.isPagingEnabled = true
    collection.isPrefetchingEnabled = false
    collection.showsHorizontalScrollIndicator = false
    collection.backgroundColor = .clear
    collection.contentInsetAdjustmentBehavior = .never
    collection.topEdgeEffect.isHidden = true
    collection.register(BoardPageCell.self, forCellWithReuseIdentifier: BoardPageCell.identifier)
    collection.register(BoardStackCell.self, forCellWithReuseIdentifier: BoardStackCell.identifier)
    collection.dataSource = self
    collection.delegate = self
    collection.accessibilityIdentifier = "artboard.pager"
    addSubview(collection)
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard collection.frame != bounds else { return }
    collection.frame = bounds
    (collection.collectionViewLayout as? UICollectionViewFlowLayout)?.itemSize = bounds.size
    collection.collectionViewLayout.invalidateLayout()
    collection.layoutIfNeeded()
    collection.contentOffset = CGPoint(x: CGFloat(index) * bounds.width, y: 0)
  }

  func cell(for board: String) -> BoardPageCell? {
    collection.visibleCells.compactMap { $0 as? BoardPageCell }.first { $0.board == board }
  }

  var visibleBoards: Set<String> {
    Set([index - 1, index, index + 1].flatMap { pages.indices.contains($0) ? pages[$0].boards : [] })
  }

  func reload(_ pages: [PagerPage], at index: Int) {
    self.pages = pages
    self.index = max(0, min(index, pages.count - 1))
    collection.setContentOffset(.zero, animated: false)
    collection.reloadData()
    collection.layoutIfNeeded()
    collection.setContentOffset(CGPoint(x: CGFloat(self.index) * collection.bounds.width, y: 0), animated: false)
  }

  func scroll(to index: Int, animated: Bool) {
    guard pages.indices.contains(index) else { return }
    self.index = index
    collection.setContentOffset(CGPoint(x: CGFloat(index) * collection.bounds.width, y: 0), animated: animated)
    if !animated { onPage?(index) }
  }

  func inset(_ insets: UIEdgeInsets, covered: UIEdgeInsets) {
    guard abs(insets.top - self.insets.top) > 1 || abs(insets.bottom - self.insets.bottom) > 1 || covered != self.covered else { return }
    self.insets = insets
    self.covered = covered
    collection.collectionViewLayout.invalidateLayout()
    for cell in collection.visibleCells {
      guard let path = collection.indexPath(for: cell), pages.indices.contains(path.item) else { continue }
      lay(cell, pages[path.item])
    }
  }

  private func lay(_ cell: UICollectionViewCell, _ page: PagerPage) {
    if let stack = cell as? BoardStackCell {
      stack.layout(sizes: page.boards.map { boardSize?($0) ?? .zero }, insets: insets)
    } else if let single = cell as? BoardPageCell {
      single.layout(boardSize: boardSize?(page.board) ?? .zero, insets: insets, covered: covered)
    }
  }

  private func configure(_ cell: UICollectionViewCell, _ page: PagerPage) {
    if let stack = cell as? BoardStackCell { configureStack?(stack, page) } else if let single = cell as? BoardPageCell { configure?(single, page) }
  }

  func setPaging(_ on: Bool) {
    collection.isScrollEnabled = on
  }

  func endZoom() {
    for case let cell as BoardPageCell in collection.visibleCells { cell.clip.board?.endZoom() }
    for case let cell as BoardStackCell in collection.visibleCells { cell.endZoom() }
  }

  func refreshVisible() {
    for cell in collection.visibleCells {
      guard let path = collection.indexPath(for: cell), pages.indices.contains(path.item) else { continue }
      configure(cell, pages[path.item])
    }
  }

  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { pages.count }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
    let page = pages[indexPath.item]
    let identifier = page.boards.count > 1 ? BoardStackCell.identifier : BoardPageCell.identifier
    let cell = collectionView.dequeueReusableCell(withReuseIdentifier: identifier, for: indexPath)
    configure(cell, page)
    lay(cell, page)
    return cell
  }

  func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
    guard pages.indices.contains(indexPath.item) else { return }
    configure(cell, pages[indexPath.item])
    lay(cell, pages[indexPath.item])
  }

  func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }
  func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { settle() }

  private func settle() {
    guard collection.bounds.width > 0 else { return }
    let next = Int((collection.contentOffset.x / collection.bounds.width).rounded())
    guard pages.indices.contains(next) else { return }
    index = next
    onPage?(next)
  }
}
