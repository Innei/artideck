import ArtideckKit
import UIKit

/// Judging from the 等你 list: verdicts and waivers go to the owner's hub while it is there, verdicts to Cloud
/// when it is not, and a button only shows when some channel can carry it.
extension VerifyViewController {
  func startJudging(_ payload: VerifyPayload) {
    let signedIn = AppSession.shared.account != nil
    let link = link
    sender = VerifySender(
      artifact: link.id,
      judged: VerifyJudged(threads: payload.threads, stale: payload.stale),
      reach: VerifyReach(hub: false, cloud: artifact.owner && signedIn),
      hub: { [weak self] body in
        guard let live = self?.live else { throw CancellationError() }
        return try await live.request(body)
      },
      cloud: { op in try await AppSession.shared.client.postVerdict(op, on: link) }
    )
    guard artifact.liveContentBase != nil, let token = AppSession.shared.account?.token else { return }
    let live = VerifyLive(link: link, token: token)
    live.onOnline = { [weak self] online in
      self?.sender?.reach.hub = online
      self?.refresh()
    }
    live.onEvent = { [weak self] event in
      if self?.sender?.received(event) == true { self?.refresh() }
    }
    self.live = live
    live.start()
  }

  /// Every card of the 等你 list shown as its entry stands now, in the place it had when the report opened.
  func refresh() {
    guard var current = payload, let sender, let evidence else { return }
    current.threads = sender.judged.threads
    current.stale = sender.judged.stale
    let receipt = VerifyReceipt(current)
    self.receipt = receipt
    let entries = Dictionary((receipt.needs + receipt.handled).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let handled = Set(receipt.handled.map(\.id))
    for slot in slots {
      guard let entry = entries[slot.id] else { continue }
      show(entry, in: slot, handled: handled.contains(slot.id), evidence: evidence)
    }
    showCounts(receipt)
    nextButton.show(count: needTargets.count)
  }

  private func show(_ entry: VerifyReceipt.Entry, in slot: VerifySlot, handled: Bool, evidence: VerifyEvidenceViews) {
    guard let sender else { return }
    let reach = sender.reach
    switch entry {
    case .claim(let claim, let state):
      if passing.contains(claim.id) || state.status == .pass {
        let undo = passing.contains(claim.id) || !reach.offers(.undo) ? nil : sender.judged.undoable(claim: claim.id)
        slot.show(VerifyDoneRow(title: claim.title, waived: false, undo: undo.map { id in { [weak self] in self?.undo(id) } }), look: "pass \(undo ?? "")")
        return
      }
      let offered = state.status == .pending && reach.offers(.verdict)
      let actions = offered ? VerifyButtons.row([
        VerifyButtons.filled(String(localized: "verify.pass"), symbol: "checkmark", id: "verify.pass.\(claim.id)") { [weak self] in self?.pass(claim) },
        VerifyButtons.outlined(String(localized: "verify.reject"), symbol: "xmark", id: "verify.reject.\(claim.id)") { [weak self] in self?.reject(claim) },
      ]) : nil
      slot.show(
        VerifyClaimView(claim: claim, state: state, folded: false, footer: actions, evidence: { evidence.views(for: claim) }),
        look: "claim \(state.status) \(state.evidenceUpdated) \(offered)"
      )
    case .gap(let gap):
      if handled {
        let undo = reach.offers(.undo) ? sender.judged.undoable(gap: gap.id) : nil
        slot.show(VerifyDoneRow(title: gap.title, waived: true, undo: undo.map { id in { [weak self] in self?.undo(id) } }), look: "waived \(undo ?? "")")
        return
      }
      let offered = reach.offers(.waive)
      let actions = offered ? VerifyButtons.row([
        VerifyButtons.outlined(String(localized: "verify.waive"), symbol: nil, id: "verify.waive.\(gap.id)") { [weak self] in self?.waive(gap) },
      ]) : nil
      slot.show(VerifyGapView(gap: gap, waived: false, footer: actions), look: "gap \(offered)")
    }
  }

  /// What still waits for you, in the web's order (gaps, then rejects, then claims to judge), among the cards here.
  var needTargets: [String] {
    let shown = Set(slots.map(\.id))
    return (receipt?.needs ?? []).map(\.id).filter(shown.contains)
  }

  func stepNeed() {
    let targets = needTargets
    guard !targets.isEmpty else { return }
    needAt = (needAt + 1) % targets.count
    guard let slot = slots.first(where: { $0.id == targets[needAt] }) else { return }
    let frame = slot.convert(slot.bounds, to: scrollView)
    let inset = scrollView.adjustedContentInset
    let lowest = -inset.top
    let highest = max(lowest, scrollView.contentSize.height + inset.bottom - scrollView.bounds.height)
    let y = min(max(frame.midY - scrollView.bounds.height / 2, lowest), highest)
    scrollView.setContentOffset(CGPoint(x: 0, y: y), animated: true)
  }

  private func pass(_ claim: VerifyClaim) {
    guard let sender, let payload, !passing.contains(claim.id) else { return }
    passing.insert(claim.id)
    UIView.performWithoutAnimation { refresh() }
    Task {
      let sent = await sender.send(.pass(claim: claim.id, hashes: payload.hashes))
      passing.remove(claim.id)
      refresh()
      if !sent { failed() }
    }
  }

  private func reject(_ claim: VerifyClaim) {
    guard let payload else { return }
    let hashes = payload.hashes
    present(VerifyComposer(kind: .reject, quote: claim.title) { [weak self] text in
      await self?.send(.reject(claim: claim.id, text: text, hashes: hashes)) ?? false
    }, animated: true)
  }

  private func waive(_ gap: VerifyGap) {
    present(VerifyComposer(kind: .waive, quote: gap.title) { [weak self] text in
      await self?.send(.waive(gap: gap.id, text: text)) ?? false
    }, animated: true)
  }

  private func undo(_ threadId: String) {
    Task {
      if !(await send(.undo(threadId: threadId))) { failed() }
    }
  }

  private func send(_ op: VerifyOp) async -> Bool {
    guard let sender else { return false }
    let sent = await sender.send(op)
    refresh()
    return sent
  }

  /// The same notice a send that does not get through gives elsewhere; the card is back as it was.
  private func failed() {
    let alert = UIAlertController(title: String(localized: "artboard.sendFailed"), message: nil, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "OK", style: .default))
    present(alert, animated: true)
  }
}
