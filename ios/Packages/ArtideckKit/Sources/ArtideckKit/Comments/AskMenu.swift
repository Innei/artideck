import Foundation

public struct AskMenuModel: Equatable, Sendable {
  public struct Row: Equatable, Sendable {
    public var value: String
    public var label: String
    public var hint: String?
    public var checked: Bool
    public var recommended: Bool
    public var enabled: Bool
    public var checkbox: Bool
  }

  public enum Restore: Equatable, Sendable {
    case recommendation, clear
  }

  public var note: String?
  public var retry: Bool
  public var rows: [Row]
  public var keepsOpen: Bool
  public var write: Bool
  public var placeholder: String?
  public var restore: Restore?
  public var comment: Bool
  public var locked: Bool
}

public enum AskPresentation: Equatable, Sendable {
  case write(prefill: String?)
  case menu(AskMenuModel)

  static func combinable(_ view: AskView, _ value: String) -> Bool {
    (view.combine ?? []).contains { $0.contains(value) }
  }

  public static func picks(after value: String, in view: AskView, current: [String]?) -> [String] {
    let base = current ?? view.choices
    return combinable(view, value) ? Asks.nextPicks(base, value, combine: view.combine) : [value]
  }

  public static func make(_ view: AskView, canAct: Bool, failed: Bool, picks pending: [String]? = nil) -> AskPresentation? {
    guard canAct, view.state != .orphan else { return nil }
    let locked = view.state != .draft
    if !locked, !failed, view.options.isEmpty, view.note == nil { return .write(prefill: view.text) }
    let picks = pending ?? view.choices
    let full = view.max.map { picks.count >= $0 } ?? false
    let ordered = view.options.filter { view.recommended.contains($0.value) } + view.options.filter { !view.recommended.contains($0.value) }
    let rows = ordered.map { option -> AskMenuModel.Row in
      let checkbox = combinable(view, option.value)
      let checked = picks.contains(option.value)
      let adds = checkbox && !checked && Asks.nextPicks(picks, option.value, combine: view.combine).count > picks.count
      return AskMenuModel.Row(
        value: option.value,
        label: option.label,
        hint: option.hint,
        checked: checked,
        recommended: view.recommended.contains(option.value),
        enabled: !locked && !(full && adds),
        checkbox: checkbox
      )
    }
    return .menu(AskMenuModel(
      note: view.note,
      retry: failed && !locked,
      rows: rows,
      keepsOpen: view.isCombined && !locked,
      write: !locked,
      placeholder: view.placeholder,
      restore: !locked && view.changed ? (view.recommended.isEmpty ? .clear : .recommendation) : nil,
      comment: locked,
      locked: locked
    ))
  }
}

public struct AskSend: Equatable, Sendable {
  public var choices: [String]
  public var text: String?

  public init(choices: [String], text: String?) {
    self.choices = choices
    self.text = text
  }
}

public struct AskMenuSession: Sendable {
  private var pending: [String: [String]] = [:]
  private var sent: [String: [String]] = [:]

  public init() {}

  public func picks(_ id: String) -> [String]? { pending[id] }

  public mutating func opened(_ id: String) {
    if pending[id] == nil { sent[id] = nil }
  }

  public mutating func pick(_ value: String, checkbox: Bool, keepsOpen: Bool, in view: AskView) -> AskSend? {
    guard keepsOpen, checkbox else {
      discard(view.id)
      return AskSend(choices: [value], text: view.text)
    }
    pending[view.id] = AskPresentation.picks(after: value, in: view, current: pending[view.id])
    return nil
  }

  public mutating func ended(_ view: AskView) -> AskSend? {
    guard let picks = pending.removeValue(forKey: view.id) else { return nil }
    sent[view.id] = picks
    guard !Asks.samePicks(picks, view.choices) || view.byRecommendation else { return nil }
    return AskSend(choices: picks, text: view.text)
  }

  public mutating func writeChoices(_ view: AskView) -> [String] {
    if let picks = pending.removeValue(forKey: view.id) ?? sent.removeValue(forKey: view.id) { return picks }
    return view.byRecommendation ? [] : view.choices
  }

  public mutating func discard(_ id: String) {
    pending[id] = nil
    sent[id] = nil
  }
}
