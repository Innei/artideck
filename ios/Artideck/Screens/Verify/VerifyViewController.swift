import ArtideckKit
import UIKit

final class VerifyViewController: UIViewController {
  let artifact: Artifact
  let link: ArtifactLink
  private let follow: (URL, UIViewController) -> Void
  let scrollView = UIScrollView()
  private let stack = UIStackView()
  private lazy var comments = CommentsStore(link: link, mode: .readOnly)
  private lazy var commentsButton = CommentsBarButton { [weak self] in self?.openComments() }
  lazy var nextButton = VerifyNextButton { [weak self] in self?.stepNeed() }
  private var titles: [String: String] = [:]
  private let statusHost = UIStackView()
  private var needsTitle: UILabel?
  var payload: VerifyPayload?
  var evidence: VerifyEvidenceViews?
  var receipt: VerifyReceipt?
  var slots: [VerifySlot] = []
  var sender: VerifySender?
  var live: VerifyLive?
  /// Claims whose pass is on its way: they fold at once and open again if it does not get through.
  var passing: Set<String> = []
  var needAt = -1

  init(artifact: Artifact, link: ArtifactLink, follow: @escaping (URL, UIViewController) -> Void) {
    self.artifact = artifact
    self.link = link
    self.follow = follow
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.largeTitleDisplayMode = .never
    navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: ArtifactMenu.make(link: link))
    toolbarItems = [.flexibleSpace(), nextButton.item, .flexibleSpace(), commentsButton.item]
    nextButton.show(count: 0)
    Task {
      await comments.load()
      setNeedsUpdateProperties()
    }
    stack.axis = .vertical
    stack.spacing = 12
    stack.translatesAutoresizingMaskIntoConstraints = false
    scrollView.alwaysBounceVertical = true
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(scrollView)
    scrollView.addSubview(stack)
    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: view.topAnchor),
      scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -48),
      stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
      stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
    ])
    stack.addArrangedSubview(DocumentHeader(symbol: "checkmark.seal", kind: String(localized: "kind.verify"), meta: ArtifactMeta.text(for: artifact)))
    guard let json = artifact.payload, let payload = try? VerifyPayload(json: json), let report = payload.report else {
      stack.addArrangedSubview(VerifyText.label(String(localized: "verify.unavailable"), size: 15, color: Palette.textSecondary))
      return
    }
    self.payload = payload
    startJudging(payload)
    build(report, payload: payload)
    refresh()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setToolbarHidden(false, animated: animated)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    navigationController?.setToolbarHidden(true, animated: animated)
    if isMovingFromParent || navigationController?.isBeingDismissed == true { live?.stop() }
  }

  override func updateProperties() {
    super.updateProperties()
    commentsButton.show(count: comments.openCount)
  }

  private func openComments() {
    let sheet = CommentsSheet(store: comments, summary: { [weak self] thread in
      let id = thread.anchor["claim"]?.string ?? thread.anchor["gap"]?.string
      return id.flatMap { self?.titles[$0] } ?? String(localized: "kind.verify")
    })
    CommentsSheet.present(sheet, from: self)
  }

  private func build(_ report: VerifyReport, payload: VerifyPayload) {
    for item in report.items {
      if case .claim(let claim) = item { titles[claim.id] = claim.title }
      if case .gap(let gap) = item { titles[gap.id] = gap.title }
    }
    let receipt = VerifyReceipt(payload)
    let evidence = VerifyEvidenceViews(payload: payload, contentBase: artifact.contentBase, webPage: link.webURL) { [weak self] url in
      guard let self else { return }
      self.follow(url, self)
    }
    self.evidence = evidence
    let title = VerifyText.label(report.title, size: 26, weight: .bold, color: Palette.text)
    title.accessibilityIdentifier = "verify.title"
    stack.addArrangedSubview(title)
    stack.setCustomSpacing(8, after: title)
    if let intro = payload.richStates(for: "").first {
      stack.addArrangedSubview(evidence.rich(intro))
    }
    stack.addArrangedSubview(statusHost)
    for board in receipt.boards {
      stack.addArrangedSubview(linkRow(symbol: "rectangle.on.rectangle", title: board.artboard, detail: VerifyText.board(board), to: payload.rows.first { $0.artboard == board.artboard }?.to))
    }
    for row in receipt.reports {
      stack.addArrangedSubview(linkRow(symbol: "checkmark.seal", title: row.verify, detail: nil, to: payload.reports.first { $0.verify == row.verify }?.to))
    }
    if receipt.tally.done && receipt.orphans.isEmpty {
      return buildDone(receipt, payload: payload, evidence: evidence)
    }
    let waiting = receipt.needs.count + receipt.orphans.count
    if waiting > 0 {
      needsTitle = section(String(localized: "verify.needs_title"), count: waiting)
      for entry in receipt.needs {
        let slot = VerifySlot(id: entry.id)
        slots.append(slot)
        stack.addArrangedSubview(slot)
      }
      if !receipt.orphans.isEmpty {
        stack.addArrangedSubview(VerifyText.label(String(localized: "verify.orphaned \(receipt.orphans.count)"), size: 14, color: .systemRed))
      }
    }
    if !receipt.handled.isEmpty {
      section(String(localized: "verify.handled_title"), count: receipt.handled.count)
      for entry in receipt.handled { stack.addArrangedSubview(card(entry, evidence: evidence, folded: true)) }
    }
    if !receipt.checked.isEmpty {
      section(String(localized: "verify.checked_title"), count: receipt.tally.checked)
      checkedViews(receipt, evidence: evidence).forEach(stack.addArrangedSubview)
    }
  }

  /// Nothing waits for you: a note that says so, and what was handled folded under two rows.
  private func buildDone(_ receipt: VerifyReceipt, payload: VerifyPayload, evidence: VerifyEvidenceViews) {
    if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(24, after: last) }
    let agent = payload.threads.flatMap(\.messages).last { $0.author == "agent" && $0.name?.isEmpty == false }?.name
    let note = VerifyDoneCard(agent: agent ?? String(localized: "verify.done.agent"))
    stack.addArrangedSubview(note)
    stack.setCustomSpacing(24, after: note)
    var rows: [UIView] = []
    if !receipt.handled.isEmpty {
      rows.append(VerifyDisclosure(title: String(localized: "verify.handled_title"), count: receipt.handled.count, id: "verify.done.handled") { [weak self] in
        receipt.handled.compactMap { self?.card($0, evidence: evidence, folded: true) }
      })
    }
    if !receipt.checked.isEmpty {
      rows.append(VerifyDisclosure(title: String(localized: "verify.checked_title"), count: receipt.tally.checked, id: "verify.done.checked") { [weak self] in
        self?.checkedViews(receipt, evidence: evidence) ?? []
      })
    }
    rows.forEach { stack.addArrangedSubview($0); stack.setCustomSpacing(0, after: $0) }
  }

  private func checkedViews(_ receipt: VerifyReceipt, evidence: VerifyEvidenceViews) -> [UIView] {
    receipt.checked.flatMap { group -> [UIView] in
      var views: [UIView] = []
      if !group.from.isEmpty { views.append(VerifyText.label(group.from, size: 12, color: Palette.textTertiary)) }
      for entry in group.claims {
        views.append(VerifyClaimView(claim: entry.claim, state: entry.state, folded: true, evidence: { evidence.views(for: entry.claim, matched: true) }))
      }
      return views
    }
  }

  func card(_ entry: VerifyReceipt.Entry, evidence: VerifyEvidenceViews, folded: Bool) -> UIView {
    switch entry {
    case .claim(let claim, let state):
      VerifyClaimView(claim: claim, state: state, folded: folded, evidence: { evidence.views(for: claim, matched: state.status == .pass) })
    case .gap(let gap):
      VerifyGapView(gap: gap, waived: folded)
    }
  }

  /// The status line and the 等你 count, from the threads as they are now.
  func showCounts(_ receipt: VerifyReceipt) {
    statusHost.arrangedSubviews.forEach { $0.removeFromSuperview() }
    statusHost.addArrangedSubview(VerifyStatusView(receipt: receipt))
    needsTitle?.attributedText = Self.heading(String(localized: "verify.needs_title"), count: receipt.needs.count + receipt.orphans.count)
  }

  @discardableResult
  private func section(_ title: String, count: Int) -> UILabel {
    let label = UILabel()
    label.numberOfLines = 0
    label.adjustsFontForContentSizeCategory = true
    label.attributedText = Self.heading(title, count: count)
    if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(28, after: last) }
    stack.addArrangedSubview(label)
    return label
  }

  private static func heading(_ title: String, count: Int) -> NSAttributedString {
    let text = NSMutableAttributedString(string: title, attributes: [.font: UIFont.scaled(22, .bold), .foregroundColor: Palette.text])
    text.append(NSAttributedString(string: "  \(count)", attributes: [.font: UIFont.scaled(17, .medium, .digits), .foregroundColor: Palette.textSecondary]))
    return text
  }

  private func linkRow(symbol: String, title: String, detail: String?, to: String?) -> UIView {
    var configuration = UIButton.Configuration.plain()
    configuration.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13))
    configuration.imagePadding = 8
    configuration.title = title
    configuration.subtitle = detail
    configuration.baseForegroundColor = Palette.text
    configuration.contentInsets = .zero
    let button = UIButton(configuration: configuration)
    button.contentHorizontalAlignment = .leading
    button.isEnabled = to != nil
    if let to, let url = URL(string: "a/\(to)", relativeTo: Cloud.origin) {
      button.addAction(UIAction { [weak self] _ in
        guard let self else { return }
        self.follow(url.absoluteURL, self)
      }, for: .primaryActionTriggered)
    }
    return button
  }
}
