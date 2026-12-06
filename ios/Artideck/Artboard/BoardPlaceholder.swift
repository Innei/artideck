import ArtideckKit
import UIKit

final class BoardPlaceholder: UIView {
  let board: String
  private let title = UILabel()
  private let ring = CAShapeLayer()
  private let check = UIImageView(image: UIImage(systemName: "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)))
  private(set) var content: UIView?
  var onTap: (() -> Void)?
  private static let radius: CGFloat = 10

  init(board: String, title text: String) {
    self.board = board
    super.init(frame: .zero)
    maximumContentSizeCategory = TypeRange.chrome
    backgroundColor = Palette.background
    layer.cornerRadius = Self.radius
    layer.cornerCurve = .continuous
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOpacity = 0.08
    layer.shadowRadius = 9
    layer.shadowOffset = CGSize(width: 0, height: 6)
    accessibilityIdentifier = "artboard.overview.\(board)"
    isAccessibilityElement = true
    accessibilityLabel = text
    accessibilityTraits = .button
    title.text = text
    title.font = .scaled(11, .medium)
    title.adjustsFontForContentSizeCategory = true
    title.textColor = Palette.textSecondary
    title.textAlignment = .center
    title.numberOfLines = 2
    addSubview(title)
    ring.fillColor = UIColor.clear.cgColor
    ring.strokeColor = Palette.accent.cgColor
    ring.lineWidth = 2.5
    ring.isHidden = true
    layer.addSublayer(ring)
    check.tintColor = .white
    check.backgroundColor = Palette.accent
    check.contentMode = .center
    check.layer.cornerRadius = 11
    check.clipsToBounds = true
    check.isHidden = true
    addSubview(check)
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
  }

  required init?(coder: NSCoder) { nil }

  @objc private func tapped() { onTap?() }

  override func layoutSubviews() {
    super.layoutSubviews()
    title.frame = bounds.insetBy(dx: 6, dy: 6)
    content?.frame = bounds
    let outer = bounds.insetBy(dx: -3.25, dy: -3.25)
    ring.path = UIBezierPath(roundedRect: outer, cornerRadius: Self.radius + 3.25).cgPath
    check.frame = CGRect(x: bounds.width - 18, y: -8, width: 22, height: 22)
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: Self.radius).cgPath
  }

  func show(chosen: Bool) {
    check.isHidden = !chosen
    ring.isHidden = !chosen
    accessibilityValue = chosen ? String(localized: "artboard.chosen") : nil
  }

  func attach(_ view: UIView) {
    guard content !== view else { return }
    content?.removeFromSuperview()
    content = view
    view.isUserInteractionEnabled = false
    view.layer.cornerRadius = Self.radius
    view.layer.cornerCurve = .continuous
    view.clipsToBounds = true
    insertSubview(view, belowSubview: check)
    view.frame = bounds
    title.isHidden = true
  }

  func detach() {
    content?.removeFromSuperview()
    content = nil
    title.isHidden = false
  }
}
