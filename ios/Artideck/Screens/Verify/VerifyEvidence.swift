import ArtideckKit
import UIKit

@MainActor
struct VerifyEvidenceViews {
  let payload: VerifyPayload
  let contentBase: URL?
  var webPage: URL? = nil
  let openURL: (URL) -> Void

  /// A claim's evidence; `matched` when its results were found to meet what was expected (checked or passed).
  func views(for claim: VerifyClaim, matched: Bool = false) -> [UIView] {
    let states = payload.richStates(for: claim.id)
    let folded = claim.evidence.contains {
      if case .rich(let xml) = $0 { xml.contains("<table") || xml.contains("<steps") } else { false }
    }
    var next = 0
    return claim.evidence.compactMap { block in
      switch block {
      case .output(let src, let missing):
        return VerifyOutputView(
          name: src,
          url: output(src),
          lines: payload.lines[src],
          missing: missing,
          open: !folded
        )
      case .rich:
        defer { next += 1 }
        return next < states.count ? rich(states[next], matched: matched) : nil
      }
    }
  }

  func rich(_ state: JSONValue, matched: Bool = false) -> UIView {
    RichEvidenceView(blocks: RichBlocks.parse(state), contentBase: contentBase, webPage: webPage, matched: matched, openURL: openURL)
  }

  private func output(_ src: String) -> URL? {
    guard let contentBase, var parts = URLComponents(url: contentBase.appending(path: src), resolvingAgainstBaseURL: false) else { return nil }
    parts.queryItems = [URLQueryItem(name: "v", value: String(format: "%.0f", payload.versions[src] ?? 0))]
    return parts.url
  }
}

final class VerifyOutputView: UIView {
  private static let limit = 200_000
  private let url: URL?
  private let missing: Bool
  private let header = UIButton(type: .system)
  private let body = UITextView()
  private let spinner = UIActivityIndicatorView(style: .medium)
  private lazy var bodyHeight = body.heightAnchor.constraint(equalToConstant: 0)
  private var task: Task<Void, Never>?
  private var loaded = false

  init(name: String, url: URL?, lines: Int?, missing: Bool, open: Bool) {
    self.url = url
    self.missing = missing
    super.init(frame: .zero)
    backgroundColor = Palette.background
    layer.cornerRadius = 10
    layer.cornerCurve = .continuous
    layer.borderWidth = 1
    layer.borderColor = Palette.separator.cgColor
    clipsToBounds = true
    var configuration = UIButton.Configuration.plain()
    configuration.title = name.split(separator: "/").last.map(String.init) ?? name
    configuration.subtitle = lines.map { String(localized: "verify.lines \($0)") }
    configuration.image = UIImage(systemName: "terminal", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11))
    configuration.imagePadding = 6
    configuration.baseForegroundColor = Palette.textSecondary
    configuration.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .scaled(12, .regular, .monospaced)
      return next
    }
    header.configuration = configuration
    header.followsTextSize()
    header.contentHorizontalAlignment = .leading
    header.addAction(UIAction { [weak self] _ in self?.flip() }, for: .primaryActionTriggered)
    body.isEditable = false
    body.backgroundColor = .clear
    body.font = .scaled(12.5, .regular, .monospaced)
    body.adjustsFontForContentSizeCategory = true
    body.textColor = Palette.text
    body.textContainerInset = UIEdgeInsets(top: 4, left: 8, bottom: 10, right: 8)
    body.isHidden = true
    let column = UIStackView(arrangedSubviews: [header, body])
    column.axis = .vertical
    column.translatesAutoresizingMaskIntoConstraints = false
    spinner.translatesAutoresizingMaskIntoConstraints = false
    addSubview(column)
    addSubview(spinner)
    NSLayoutConstraint.activate([
      column.topAnchor.constraint(equalTo: topAnchor),
      column.bottomAnchor.constraint(equalTo: bottomAnchor),
      column.leadingAnchor.constraint(equalTo: leadingAnchor),
      column.trailingAnchor.constraint(equalTo: trailingAnchor),
      spinner.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      spinner.centerYAnchor.constraint(equalTo: header.centerYAnchor),
      bodyHeight,
    ])
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
      self.layer.borderColor = Palette.separator.cgColor
    }
    if open { flip() }
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !body.isHidden, bounds.width > 0 else { return }
    let height = min(body.sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude)).height, 320)
    if abs(bodyHeight.constant - height) > 0.5 { bodyHeight.constant = height }
  }

  private func flip() {
    body.isHidden.toggle()
    guard !body.isHidden, !loaded else { return setNeedsLayout() }
    loaded = true
    guard !missing, let url else { return show(String(localized: "verify.output.missing"), failed: true) }
    spinner.startAnimating()
    task = Task { [weak self] in
      let text: String?
      do {
        let (data, response) = try await URLSession.shared.data(from: url)
        text = (response as? HTTPURLResponse)?.statusCode == 200 ? String(decoding: data.prefix(Self.limit), as: UTF8.self) : nil
      } catch {
        text = nil
      }
      guard let self, !Task.isCancelled else { return }
      self.spinner.stopAnimating()
      self.show(text ?? String(localized: "verify.output.failed"), failed: text == nil)
    }
  }

  private func show(_ text: String, failed: Bool) {
    body.text = text
    body.textColor = failed ? Palette.textTertiary : Palette.text
    setNeedsLayout()
  }

  deinit {
    task?.cancel()
  }
}

final class VerifyStatusView: UIStackView {
  init(receipt: VerifyReceipt) {
    super.init(frame: .zero)
    axis = .horizontal
    spacing = 6
    alignment = .center
    let tally = receipt.tally
    var parts: [(String, UIColor)] = []
    if tally.done {
      let passed = receipt.handled.filter { if case .claim = $0 { true } else { false } }.count
      let waived = receipt.handled.count - passed
      parts.append((String(localized: "verify.done"), Palette.textSecondary))
      if passed > 0 { parts.append((String(localized: "verify.passedCount \(passed)"), Palette.textSecondary)) }
      if waived > 0 { parts.append((String(localized: "verify.waivedCount \(waived)"), Palette.textSecondary)) }
    }
    if tally.notVerified > 0 { parts.append((String(localized: "verify.notVerified \(tally.notVerified)"), .systemOrange)) }
    if tally.rejected > 0 { parts.append((String(localized: "verify.rejected \(tally.rejected)"), .systemRed)) }
    if tally.needYou > 0 { parts.append((String(localized: "verify.needYou \(tally.needYou)"), Palette.textSecondary)) }
    if tally.checked > 0 { parts.append((String(localized: "verify.checked \(tally.checked)"), Palette.textSecondary)) }
    let text = NSMutableAttributedString()
    for (index, part) in parts.enumerated() {
      if index > 0 { text.append(NSAttributedString(string: " · ", attributes: [.foregroundColor: Palette.textTertiary])) }
      text.append(NSAttributedString(string: part.0, attributes: [.foregroundColor: part.1]))
    }
    let label = VerifyText.label("", size: 14, color: Palette.textSecondary)
    label.attributedText = text
    label.font = .scaled(14, .medium)
    label.adjustsFontForContentSizeCategory = true
    addArrangedSubview(label)
  }

  required init(coder: NSCoder) { fatalError() }
}

@MainActor
enum VerifyText {
  static func label(_ text: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .scaled(size, weight)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = color
    label.numberOfLines = 0
    return label
  }

  static func board(_ board: VerifyBoard) -> String {
    if board.pass == board.total { return String(localized: "verify.board.passed \(board.pass)") }
    return String(localized: "verify.board.waiting \(board.pending) \(board.total)")
  }
}
