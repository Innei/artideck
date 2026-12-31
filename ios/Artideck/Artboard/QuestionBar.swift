import ArtideckKit
import UIKit

final class QuestionBar: UIView {
  var onQuestions: (() -> Void)?
  var onComments: (() -> Void)? { didSet { commentsButton.isHidden = onComments == nil } }
  var onMark: (() -> Void)?
  /// Whether 框选 can start on the board shown; the menu leaves the action out when it can't.
  var canMark: (() -> Bool)?
  var onTweaks: (() -> Void)?
  var onOverview: (() -> Void)? { didSet { overviewButton.isHidden = onOverview == nil } }
  var onAction: (() -> Void)?
  var onReject: (() -> Void)?

  private let glass = UIVisualEffectView(effect: UIGlassEffect())
  private let caption = UILabel()
  private let titleLabel = UILabel()
  private let questionsButton = UIButton(type: .system)
  private let commentsButton = UIButton(type: .system)
  private let tweaksButton = UIButton(type: .system)
  private let overviewButton = UIButton(type: .system)
  private let rejectButton = UIButton(configuration: BarButton.pill(prominent: false, title: nil))
  private let actionButton = UIButton(configuration: BarButton.pill(prominent: true, title: nil))
  private let badge = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    maximumContentSizeCategory = TypeRange.chrome
    rejectButton.followsTextSize()
    actionButton.followsTextSize()
    glass.layer.cornerRadius = 26
    glass.layer.cornerCurve = .continuous
    glass.clipsToBounds = true
    glass.translatesAutoresizingMaskIntoConstraints = false
    addSubview(glass)
    caption.font = .scaled(13, .regular, .digits)
    caption.adjustsFontForContentSizeCategory = true
    caption.textColor = Palette.textSecondary
    caption.accessibilityIdentifier = "artboard.bar.caption"
    titleLabel.font = .scaled(17, .semibold)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.textColor = Palette.text
    titleLabel.accessibilityIdentifier = "artboard.bar.title"
    icon(questionsButton, "chevron.up", String(localized: "artboard.questions"))
    questionsButton.addAction(UIAction { [weak self] _ in self?.onQuestions?() }, for: .primaryActionTriggered)
    questionsButton.accessibilityIdentifier = "artboard.bar.questions"
    icon(commentsButton, "bubble.left", String(localized: "comments.title"))
    icon(tweaksButton, "slider.horizontal.3", String(localized: "artboard.tweaks"))
    icon(overviewButton, "square.grid.2x2", String(localized: "artboard.overview"))
    commentsButton.accessibilityIdentifier = "artboard.bar.comments"
    tweaksButton.accessibilityIdentifier = "artboard.bar.tweaks"
    overviewButton.accessibilityIdentifier = "artboard.bar.overview"
    commentsButton.showsMenuAsPrimaryAction = true
    commentsButton.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in
      var items: [UIMenuElement] = []
      if let mark = self?.onMark, self?.canMark?() ?? true {
        items.append(UIAction(title: String(localized: "artboard.mark.action"), image: UIImage(systemName: "viewfinder")) { _ in mark() }.identified("artboard.mark.action"))
      }
      items.append(UIAction(title: String(localized: "artboard.comments.all"), image: UIImage(systemName: "bubble.left.and.bubble.right")) { _ in self?.onComments?() }.identified("artboard.comments.all"))
      completion(items)
    }])
    tweaksButton.addAction(UIAction { [weak self] _ in self?.onTweaks?() }, for: .primaryActionTriggered)
    overviewButton.addAction(UIAction { [weak self] _ in self?.onOverview?() }, for: .primaryActionTriggered)
    actionButton.addAction(UIAction { [weak self] _ in self?.onAction?() }, for: .primaryActionTriggered)
    rejectButton.accessibilityIdentifier = "artboard.bar.reject"
    rejectButton.addAction(UIAction { [weak self] _ in self?.onReject?() }, for: .primaryActionTriggered)
    badge.font = .scaled(10, .bold, .digits)
    badge.adjustsFontForContentSizeCategory = true
    badge.textColor = .white
    badge.textAlignment = .center
    badge.isUserInteractionEnabled = false
    badge.backgroundColor = Palette.accent
    badge.layer.cornerRadius = 8
    badge.layer.masksToBounds = true
    badge.isHidden = true
    badge.translatesAutoresizingMaskIntoConstraints = false
    commentsButton.addSubview(badge)
    commentsButton.isHidden = true
    tweaksButton.isHidden = true
    overviewButton.isHidden = true

    let text = UIStackView(arrangedSubviews: [caption, titleLabel])
    text.axis = .vertical
    text.spacing = 1
    text.isUserInteractionEnabled = true
    text.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tappedTitle)))
    text.setContentHuggingPriority(.defaultLow, for: .horizontal)
    text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let top = UIStackView(arrangedSubviews: [text, questionsButton])
    top.alignment = .center
    let tools = UIStackView(arrangedSubviews: [commentsButton, tweaksButton, overviewButton])
    let gap = UIView()
    gap.setContentHuggingPriority(.defaultLow, for: .horizontal)
    let actions = UIStackView(arrangedSubviews: [rejectButton, actionButton])
    actions.spacing = 8
    let bottom = UIStackView(arrangedSubviews: [tools, gap, actions])
    bottom.alignment = .center
    let column = UIStackView(arrangedSubviews: [top, bottom])
    column.axis = .vertical
    column.spacing = 6
    column.translatesAutoresizingMaskIntoConstraints = false
    glass.contentView.addSubview(column)
    NSLayoutConstraint.activate([
      glass.topAnchor.constraint(equalTo: topAnchor),
      glass.bottomAnchor.constraint(equalTo: bottomAnchor),
      glass.leadingAnchor.constraint(equalTo: leadingAnchor),
      glass.trailingAnchor.constraint(equalTo: trailingAnchor),
      column.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 12),
      column.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -10),
      column.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor, constant: 18),
      column.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor, constant: -12),
      tools.leadingAnchor.constraint(equalTo: column.leadingAnchor, constant: -12),
      top.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
      actionButton.heightAnchor.constraint(equalToConstant: 44),
      rejectButton.heightAnchor.constraint(equalToConstant: 44),
      badge.topAnchor.constraint(equalTo: commentsButton.topAnchor, constant: 6),
      badge.trailingAnchor.constraint(equalTo: commentsButton.trailingAnchor, constant: -4),
      badge.heightAnchor.constraint(equalToConstant: 16),
      badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 16),
    ])
  }

  required init?(coder: NSCoder) { nil }

  @objc private func tappedTitle() { onQuestions?() }

  private func icon(_ button: UIButton, _ symbol: String, _ label: String) {
    var config = UIButton.Configuration.plain()
    config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular))
    config.baseForegroundColor = Palette.text
    config.contentInsets = .zero
    button.configuration = config
    button.accessibilityLabel = label
    button.setContentHuggingPriority(.required, for: .horizontal)
    button.widthAnchor.constraint(equalToConstant: 44).isActive = true
    button.heightAnchor.constraint(equalToConstant: 44).isActive = true
  }

  func show(_ bar: PagerBar, comments: Int, tweaks: Bool, canAct: Bool, canUndo: Bool) {
    var parts = [String(localized: "artboard.question \(bar.questionIndex) \(bar.questionTotal)")]
    switch bar.action {
    case .submitted, .correct: break
    default:
      if let progress = bar.progress { parts.append(String(localized: "artboard.progress \(progress.chosen) \(progress.total)")) }
    }
    switch bar.action {
    case .submitted:
      parts.append(String(localized: "artboard.submitted"))
    case .correct:
      parts.append(String(localized: "artboard.submitted"))
      if let name = bar.receipt?.name { parts.append(String(localized: "artboard.received.by \(name)")) } else { parts.append(String(localized: "artboard.received")) }
    default:
      if bar.changed != nil { parts.append(String(localized: "artboard.correcting")) }
    }
    if let at = bar.provenance?.capturedAt {
      parts.append(String(localized: "artboard.captured \(RelativeDateTimeFormatter().localizedString(for: at, relativeTo: .now))"))
    }
    caption.text = parts.joined(separator: " · ")
    titleLabel.text = bar.title
    badge.text = comments > 99 ? "99+" : "\(comments)"
    badge.isHidden = comments == 0
    commentsButton.accessibilityValue = comments > 0 ? "\(comments)" : nil
    tweaksButton.isHidden = !tweaks
    rejectButton.isHidden = true
    actionButton.isHidden = false
    actionButton.isEnabled = canAct
    var prominent = true
    var title: String?
    var image: String?
    switch bar.action {
    case .choose:
      title = String(localized: "artboard.choose")
      image = "checkmark"
    case .chosen:
      prominent = false
      title = String(localized: "artboard.chosen")
      image = "checkmark.circle.fill"
    case .submit:
      title = switch bar.changed {
      case nil: String(localized: "artboard.submitRound")
      case let changed? where changed.isEmpty: String(localized: "artboard.keepPicks")
      default: String(localized: "artboard.sendCorrection")
      }
    case .correct:
      prominent = false
      title = String(localized: "artboard.correct")
      image = "pencil"
    case .submitted:
      prominent = false
      title = String(localized: "artboard.withdraw")
      image = "arrow.uturn.backward"
    case .closed:
      prominent = false
      title = String(localized: "artboard.closed")
      actionButton.isEnabled = false
    case .verdict(let state):
      rejectButton.isHidden = false
      var reject = String(localized: "artboard.reject")
      switch state {
      case .pass:
        prominent = false
        title = String(localized: "artboard.passed")
        image = "checkmark.seal.fill"
        actionButton.isEnabled = canAct && canUndo
        rejectButton.isEnabled = canAct
      case .reject:
        title = String(localized: "artboard.pass")
        reject = String(localized: "artboard.rejected")
        rejectButton.isEnabled = false
      case .pending:
        title = String(localized: "artboard.pass")
        rejectButton.isEnabled = canAct
      }
      rejectButton.configuration = BarButton.pill(prominent: false, title: reject)
    case .none:
      actionButton.isHidden = true
    }
    actionButton.configuration = BarButton.pill(prominent: prominent, title: title, image: image)
    actionButton.accessibilityIdentifier = "artboard.bar.action.\(Self.key(bar.action))"
  }

  private static func key(_ action: PagerBar.Action) -> String {
    switch action {
    case .choose: "choose"
    case .chosen: "chosen"
    case .submit: "submit"
    case .submitted: "submitted"
    case .correct: "correct"
    case .closed: "closed"
    case .verdict(.pass): "passed"
    case .verdict(.reject): "rejected"
    case .verdict(.pending): "pending"
    case .none: "none"
    }
  }
}

extension UIAction {
  func identified(_ id: String) -> UIAction {
    accessibilityIdentifier = id
    return self
  }
}
