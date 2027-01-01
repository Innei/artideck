import ArtideckKit
import UIKit

final class ThreadHeaderView: UITableViewHeaderFooterView {
  static let reuse = "thread"
  private let summary = UILabel()
  private let status = UILabel()
  private let button = UIButton(type: .system)
  var onTap: (() -> Void)?

  override init(reuseIdentifier: String?) {
    super.init(reuseIdentifier: reuseIdentifier)
    summary.font = .scaled(13, .medium)
    summary.adjustsFontForContentSizeCategory = true
    summary.textColor = Palette.textSecondary
    summary.lineBreakMode = .byTruncatingTail
    status.font = .scaled(12, .medium)
    status.adjustsFontForContentSizeCategory = true
    status.textColor = Palette.textTertiary
    status.setContentHuggingPriority(.required, for: .horizontal)
    status.setContentCompressionResistancePriority(.required, for: .horizontal)
    let bar = UIView()
    bar.backgroundColor = Palette.accent
    bar.layer.cornerRadius = 1
    bar.widthAnchor.constraint(equalToConstant: 2).isActive = true
    let row = UIStackView(arrangedSubviews: [bar, summary, status])
    row.spacing = 8
    row.alignment = .fill
    row.isUserInteractionEnabled = false
    row.translatesAutoresizingMaskIntoConstraints = false
    button.translatesAutoresizingMaskIntoConstraints = false
    button.addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .primaryActionTriggered)
    contentView.addSubview(button)
    contentView.addSubview(row)
    NSLayoutConstraint.activate([
      row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 18),
      row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
      row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
      row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
      button.topAnchor.constraint(equalTo: contentView.topAnchor),
      button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
      button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
      button.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
    ])
    var background = UIBackgroundConfiguration.clear()
    background.backgroundColor = Palette.background
    backgroundConfiguration = background
  }

  required init?(coder: NSCoder) { nil }

  func show(summary text: String, resolved: Bool, selected: Bool = false) {
    summary.text = text
    var background = UIBackgroundConfiguration.clear()
    background.backgroundColor = selected ? Palette.accent.withAlphaComponent(0.06) : Palette.background
    backgroundConfiguration = background
    status.text = resolved ? String(localized: "comments.resolved") : nil
    status.isHidden = !resolved
  }
}

final class MessageCell: UITableViewCell {
  static let reuse = "message"
  private let avatar = UILabel()
  private let name = UILabel()
  private let time = UILabel()
  private let body = UILabel()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    selectionStyle = .none
    backgroundColor = Palette.background
    avatar.font = .scaled(11, .semibold)
    avatar.adjustsFontForContentSizeCategory = true
    avatar.textAlignment = .center
    avatar.textColor = Palette.textSecondary
    avatar.backgroundColor = Palette.surface
    avatar.layer.cornerRadius = 12
    avatar.layer.masksToBounds = true
    name.font = .scaled(14, .semibold)
    name.adjustsFontForContentSizeCategory = true
    name.textColor = Palette.text
    time.font = .scaled(12)
    time.adjustsFontForContentSizeCategory = true
    time.textColor = Palette.textTertiary
    body.font = .scaled(15)
    body.adjustsFontForContentSizeCategory = true
    body.textColor = Palette.text
    body.numberOfLines = 0
    let meta = UIStackView(arrangedSubviews: [name, time, UIView()])
    meta.spacing = 6
    meta.alignment = .firstBaseline
    let column = UIStackView(arrangedSubviews: [meta, body])
    column.axis = .vertical
    column.spacing = 3
    for view in [avatar, column] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      contentView.addSubview(view)
    }
    NSLayoutConstraint.activate([
      avatar.widthAnchor.constraint(equalToConstant: 24),
      avatar.heightAnchor.constraint(equalToConstant: 24),
      avatar.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
      avatar.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
      column.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 10),
      column.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
      column.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
      column.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
    ])
  }

  required init?(coder: NSCoder) { nil }

  func show(_ message: CommentMessage) {
    let who = message.name ?? String(localized: message.author == .agent ? "comments.agent" : "comments.someone")
    avatar.text = message.author == .agent ? "AI" : who.prefix(1).uppercased()
    name.text = who
    time.text = CommentTime.text(message.at)
    body.text = message.text
  }
}

enum CommentTime {
  static func text(_ stamp: String) -> String? {
    let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    guard let date = (try? fractional.parse(stamp)) ?? (try? Date.ISO8601FormatStyle().parse(stamp)) else { return nil }
    return Calendar.current.isDateInToday(date)
      ? date.formatted(date: .omitted, time: .shortened)
      : date.formatted(date: .abbreviated, time: .shortened)
  }
}
