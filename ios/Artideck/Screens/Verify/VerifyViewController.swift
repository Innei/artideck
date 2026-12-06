import ArtideckDocument
import ArtideckKit
import UIKit

final class VerifyViewController: UIViewController {
  private let artifact: Artifact
  private let link: ArtifactLink
  private let follow: (URL, UIViewController) -> Void
  private let scrollView = UIScrollView()
  private let stack = UIStackView()
  private lazy var comments = CommentsStore(link: link, mode: .readOnly)
  private lazy var commentsButton = CommentsBarButton { [weak self] in self?.openComments() }
  private var titles: [String: String] = [:]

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
    toolbarItems = [.flexibleSpace(), commentsButton.item]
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
    build(report, payload: payload)
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setToolbarHidden(false, animated: animated)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    navigationController?.setToolbarHidden(true, animated: animated)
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
    let evidence = VerifyEvidenceViews(payload: payload, contentBase: artifact.contentBase) { [weak self] url in
      guard let self else { return }
      self.follow(url, self)
    }
    let title = VerifyText.label(report.title, size: 26, weight: .bold, color: Palette.text)
    title.accessibilityIdentifier = "verify.title"
    stack.addArrangedSubview(title)
    stack.setCustomSpacing(8, after: title)
    if let intro = payload.richStates(for: "").first {
      stack.addArrangedSubview(evidence.rich(intro))
    }
    stack.addArrangedSubview(VerifyStatusView(tally: receipt.tally))
    for board in receipt.boards {
      stack.addArrangedSubview(linkRow(symbol: "rectangle.on.rectangle", title: board.artboard, detail: VerifyText.board(board), to: payload.rows.first { $0.artboard == board.artboard }?.to))
    }
    for row in receipt.reports {
      stack.addArrangedSubview(linkRow(symbol: "checkmark.seal", title: row.verify, detail: nil, to: payload.reports.first { $0.verify == row.verify }?.to))
    }
    let waiting = receipt.needs.count + receipt.orphans.count
    if waiting > 0 {
      section(String(localized: "verify.needs_title"), count: waiting)
      for entry in receipt.needs { stack.addArrangedSubview(card(entry, evidence: evidence, folded: false)) }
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
      for group in receipt.checked {
        if !group.from.isEmpty {
          let from = VerifyText.label(group.from, size: 12, color: Palette.textTertiary)
          stack.addArrangedSubview(from)
          stack.setCustomSpacing(6, after: from)
        }
        for entry in group.claims {
          stack.addArrangedSubview(VerifyClaimView(claim: entry.claim, state: entry.state, folded: true, evidence: { evidence.views(for: entry.claim) }))
        }
      }
    }
  }

  private func card(_ entry: VerifyReceipt.Entry, evidence: VerifyEvidenceViews, folded: Bool) -> UIView {
    switch entry {
    case .claim(let claim, let state):
      VerifyClaimView(claim: claim, state: state, folded: folded, evidence: { evidence.views(for: claim) })
    case .gap(let gap):
      VerifyGapView(gap: gap, waived: folded)
    }
  }

  private func section(_ title: String, count: Int) {
    let label = VerifyText.label("\(title)  \(count)", size: 20, weight: .semibold, color: Palette.text)
    if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(28, after: last) }
    stack.addArrangedSubview(label)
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
