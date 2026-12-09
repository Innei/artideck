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
