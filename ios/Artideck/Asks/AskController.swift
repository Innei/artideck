import ArtideckDocument
import ArtideckKit
import UIKit

@MainActor
final class AskController: AskPresenter {
  private let documentView: DocumentView
  private let comments: CommentsStore
  weak var host: UIViewController?
  var onChange: (() -> Void)?
  var onComment: ((AskView) -> Void)?
  private(set) var views: [AskView] = []
  private(set) var busy = false
  private(set) var barFailed = false
  private var failed: [String: CommentPost] = [:]
  private var session = AskMenuSession()
  private var sending: Task<Void, Never>?

  init(documentView: DocumentView, comments: CommentsStore) {
    self.documentView = documentView
    self.comments = comments
  }

  var barState: AskBarState? {
    guard comments.isLive else { return nil }
    return AskBarState.make(views: views, canAct: comments.canWrite, canWithdraw: Asks.canWithdraw(comments.page?.threads ?? []))
  }

  func refresh() {
    let asks = documentView.asks()
    views = Asks.views(asks, threads: comments.page?.threads ?? []).filter { $0.state != .orphan }
    failed = failed.filter { id, _ in views.contains { $0.id == id } }
    let looks = Dictionary(uniqueKeysWithValues: views.map { view in
      (view.id, AskTagLook.make(view, failed: failed[view.id] != nil, attempted: failed[view.id].flatMap(Self.attempted)))
    })
    documentView.showAsks(looks, presenter: comments.page == nil ? nil : self)
    onChange?()
  }

  private func view(_ id: String) -> AskView? { views.first { $0.id == id } }

  private static func attempted(_ post: CommentPost) -> String? {
    if case .answer(_, _, _, let text) = post { return text }
    return nil
  }

  private func canAct(_ view: AskView) -> Bool {
    guard comments.canWrite else { return false }
    if !comments.isLive, Asks.isApproval(view.id) { return comments.page?.canRemove == true }
    return true
  }

  private func presentation(_ id: String) -> AskPresentation? {
    guard let view = view(id) else { return nil }
    return AskPresentation.make(view, canAct: canAct(view), failed: failed[id] != nil, picks: session.picks(id))
  }

  func askMenu(_ id: String) -> UIMenu? {
    session.opened(id)
    guard case .menu(let model) = presentation(id), let view = view(id) else { return nil }
    return menu(model, for: view)
  }

  func askTapped(_ id: String, from source: UIView) {
    guard case .write(let prefill) = presentation(id), let view = view(id) else { return }
    write(view, prefill: prefill, choices: view.byRecommendation ? [] : view.choices)
  }

  func askMenuEnded(_ id: String) {
    guard let view = view(id), let send = session.ended(view) else { return }
    answer(view, choices: send.choices, text: send.text)
  }

  func firstBlank() -> String? {
    guard case .draft(_, _, let blank) = barState, let id = blank.first else { return nil }
    return view(id)?.blockId
  }

  private func question(_ view: AskView) -> String {
    let text = documentView.blockText(view.blockId) ?? ""
    return text.count > 80 ? String(text.prefix(80)) + "…" : text
  }

  private func menu(_ model: AskMenuModel, for view: AskView) -> UIMenu {
    var sections: [UIMenuElement] = []
    if let note = model.note {
      sections.append(UIMenu(options: .displayInline, children: [
        UIAction(title: note, subtitle: view.noteBy, image: UIImage(systemName: "text.bubble"), attributes: .disabled) { _ in },
      ]))
    }
    if model.retry {
      sections.append(UIAction(title: String(localized: "ask.retry"), image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
        self?.session.discard(view.id)
        self?.retry(view.id)
      })
    }
    let actions = model.rows.map { row in
      let title = row.recommended ? String(localized: "ask.option.recommended \(row.label)") : row.label
      var attributes: UIMenuElement.Attributes = row.enabled ? [] : .disabled
      if model.keepsOpen, row.checkbox { attributes.insert(.keepsMenuPresented) }
      let action = UIAction(title: title, subtitle: row.hint, attributes: attributes, state: row.checked ? .on : .off) { [weak self] _ in
        self?.pick(row.value, checkbox: row.checkbox, in: view, keepsOpen: model.keepsOpen)
      }
      action.accessibilityIdentifier = "ask.option.\(row.value)"
      return action
    }
    if !actions.isEmpty { sections.append(UIMenu(options: .displayInline, children: actions)) }
    var tail: [UIMenuElement] = []
    if model.write {
      tail.append(UIAction(title: model.placeholder ?? String(localized: "ask.write"), image: UIImage(systemName: "square.and.pencil")) { [weak self] _ in
        guard let self else { return }
        write(view, prefill: view.text, choices: session.writeChoices(view))
      })
    }
    if let restore = model.restore {
      let title = restore == .recommendation ? String(localized: "ask.restore") : String(localized: "ask.clear")
      tail.append(UIAction(title: title, image: UIImage(systemName: "arrow.uturn.backward")) { [weak self] _ in
        self?.session.discard(view.id)
        self?.answer(view, choices: [], text: nil)
      })
    }
    if model.comment {
      tail.append(UIAction(title: String(localized: "ask.comment"), image: UIImage(systemName: "text.bubble")) { [weak self] _ in
        self?.onComment?(view)
      })
    }
    if !tail.isEmpty { sections.append(UIMenu(options: .displayInline, children: tail)) }
    return UIMenu(title: question(view), children: sections)
  }

  private func pick(_ value: String, checkbox: Bool, in view: AskView, keepsOpen: Bool) {
    if let send = session.pick(value, checkbox: checkbox, keepsOpen: keepsOpen, in: view) {
      answer(view, choices: send.choices, text: send.text)
      return
    }
    guard case .menu(let model) = presentation(view.id) else { return }
    documentView.updateVisibleAskMenu(view.id, menu(model, for: view))
  }

  private func write(_ view: AskView, prefill: String?, choices: [String]) {
    let alert = UIAlertController(title: question(view), message: nil, preferredStyle: .alert)
    alert.addTextField { field in
      field.text = prefill
      field.placeholder = view.placeholder ?? String(localized: "ask.write")
      field.accessibilityIdentifier = "ask.write.field"
    }
    alert.addAction(UIAlertAction(title: String(localized: "ask.cancel"), style: .cancel))
    alert.addAction(UIAlertAction(title: String(localized: "ask.done"), style: .default) { [weak self, weak alert] _ in
      let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      self?.answer(view, choices: choices, text: text.isEmpty ? nil : text)
    })
    host?.present(alert, animated: true)
  }

  private func answer(_ view: AskView, choices: [String], text: String?) {
    send(.answer(ask: view.id, choices: choices, answer: text, text: Asks.answerText(view.options, choices: choices, answer: text)), for: view.id)
  }

  private func retry(_ id: String) {
    guard let post = failed[id] else { return }
    send(post, for: id)
  }

  private func send(_ post: CommentPost, for id: String) {
    let previous = sending
    sending = Task {
      await previous?.value
      let ok = await comments.post(post)
      if ok { failed[id] = nil } else { failed[id] = post }
      refresh()
    }
  }

  func submit() { runBar { await $0.comments.post(.submit) } }

  func withdraw() { runBar { await $0.comments.post(.withdraw) } }

  func decide(_ id: String, choice: String) {
    guard let view = view(id) else { return }
    runBar { controller in
      let answered = await controller.comments.post(.answer(ask: id, choices: [choice], answer: nil, text: Asks.answerText(view.options, choices: [choice], answer: nil)))
      return answered ? await controller.comments.post(.submit) : false
    }
  }

  private func runBar(_ work: @escaping (AskController) async -> Bool) {
    guard !busy else { return }
    busy = true
    barFailed = false
    onChange?()
    Task {
      let ok = await work(self)
      busy = false
      barFailed = !ok
      refresh()
    }
  }
}
