import ArtideckKit
import UIKit

public struct AskTagLook: Equatable, Sendable {
  public enum Kind: Sendable {
    case recommended, pending, draft, sent, settled, failed
  }

  public let kind: Kind
  public let answer: String?

  public static func make(_ view: AskView, failed: Bool, attempted: String? = nil) -> AskTagLook {
    let labels = view.choices.map { pick in view.options.first { $0.value == pick }?.label ?? pick }
    let picked = labels.isEmpty ? nil : labels.joined(separator: " + ")
    let answer = view.text ?? picked
    if failed { return AskTagLook(kind: .failed, answer: attempted ?? answer) }
    switch view.state {
    case .settled: return AskTagLook(kind: .settled, answer: answer)
    case .submitted: return AskTagLook(kind: .sent, answer: answer)
    case .draft, .orphan:
      if view.byRecommendation { return AskTagLook(kind: .recommended, answer: picked) }
      return answer == nil ? AskTagLook(kind: .pending, answer: nil) : AskTagLook(kind: .draft, answer: answer)
    }
  }

  var symbol: String {
    switch kind {
    case .recommended, .pending: "questionmark.circle"
    case .draft, .sent: "checkmark.circle.fill"
    case .settled: "checkmark.bubble.fill"
    case .failed: "exclamationmark.circle.fill"
    }
  }

  var text: String {
    answer ?? String(localized: "document.ask.pending", bundle: .module)
  }

  var badge: String? {
    kind == .recommended ? String(localized: "document.ask.recommended", bundle: .module) : nil
  }

  var color: UIColor {
    switch kind {
    case .recommended, .pending, .sent, .settled: DocumentPalette.textSecondary
    case .draft: DocumentPalette.accent
    case .failed: .systemRed
    }
  }

  var fill: UIColor {
    switch kind {
    case .draft: DocumentPalette.accent.withAlphaComponent(0.08)
    case .failed: UIColor.systemRed.withAlphaComponent(0.08)
    default: DocumentPalette.fill
    }
  }
}

@MainActor
public protocol AskPresenter: AnyObject {
  func askMenu(_ id: String) -> UIMenu?
  func askTapped(_ id: String, from view: UIView)
  func askMenuEnded(_ id: String)
}

final class AskButton: UIButton {
  static weak var showing: AskButton?
  var askId = ""
  weak var presenter: AskPresenter?

  func arm(_ id: String, presenter: AskPresenter) {
    askId = id
    self.presenter = presenter
    let wantsMenu = presenter.askMenu(id) != nil
    showsMenuAsPrimaryAction = wantsMenu
    menu = wantsMenu ? UIMenu(title: presenter.askMenu(id)?.title ?? "", children: [UIDeferredMenuElement.uncached { [weak self] completion in
      guard let self, let menu = self.presenter?.askMenu(self.askId) else { return completion([]) }
      completion(menu.children)
    }]) : nil
    removeTarget(nil, action: nil, for: .primaryActionTriggered)
    if !wantsMenu { addTarget(self, action: #selector(tapped), for: .primaryActionTriggered) }
  }

  @objc private func tapped() {
    presenter?.askTapped(askId, from: self)
  }

  override func contextMenuInteraction(_ interaction: UIContextMenuInteraction, willDisplayMenuFor configuration: UIContextMenuConfiguration, animator: (any UIContextMenuInteractionAnimating)?) {
    super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
    Self.showing = self
  }

  override func contextMenuInteraction(_ interaction: UIContextMenuInteraction, willEndFor configuration: UIContextMenuConfiguration, animator: (any UIContextMenuInteractionAnimating)?) {
    super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
    if Self.showing === self { Self.showing = nil }
    let id = askId
    if let animator {
      animator.addCompletion { [weak self] in self?.presenter?.askMenuEnded(id) }
    } else {
      presenter?.askMenuEnded(id)
    }
  }
}
