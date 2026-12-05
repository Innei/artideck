import Foundation

public enum TweakValue: Equatable, Sendable {
  case string(String)
  case number(Double)
  case bool(Bool)

  public init?(_ json: JSONValue?) {
    switch json {
    case .string(let value): self = .string(value)
    case .number(let value): self = .number(value)
    case .bool(let value): self = .bool(value)
    default: return nil
    }
  }

  public var json: JSONValue {
    switch self {
    case .string(let value): .string(value)
    case .number(let value): .number(value)
    case .bool(let value): .bool(value)
    }
  }
}

public struct TweakOption: Equatable, Sendable {
  public var value: String
  public var label: String
}

public struct TweakControl: Equatable, Sendable {
  public enum Kind: String, Sendable { case color, range, number, boolean, choice = "enum", text }

  public var key: String
  public var type: Kind
  public var label: String
  public var defaultValue: TweakValue
  public var section: String?
  public var min: Double?
  public var max: Double?
  public var step: Double?
  public var options: [TweakOption]?

  public var json: JSONValue {
    var object: [String: JSONValue] = ["type": .string(type.rawValue), "label": .string(label), "default": defaultValue.json]
    if let section { object["section"] = .string(section) }
    if let min { object["min"] = .number(min) }
    if let max { object["max"] = .number(max) }
    if let step { object["step"] = .number(step) }
    if let options { object["options"] = .array(options.map { ["value": .string($0.value), "label": .string($0.label)] }) }
    return .object(object)
  }

  func accepts(_ value: TweakValue?) -> Bool {
    switch (type, value) {
    case (.text, .string(let text)?): return Tweaks.isText(text)
    case (.color, .string(let text)?): return Tweaks.isColor(text)
    case (.boolean, .bool?): return true
    case (.choice, .string(let text)?): return options?.contains { $0.value == text } == true
    case (.number, .number(let number)?), (.range, .number(let number)?):
      guard Tweaks.isNumber(number), min.map({ number >= $0 }) ?? true, max.map({ number <= $0 }) ?? true else { return false }
      guard let step else { return true }
      let steps = (number - (min ?? 0)) / step
      return abs(steps - jsRound(steps)) < 1e-7
    default: return false
    }
  }
}

public struct TweakSchema: Equatable, Sendable {
  public var controls: [TweakControl]

  public func control(_ key: String) -> TweakControl? { controls.first { $0.key == key } }
  public var defaults: [String: TweakValue] { Dictionary(uniqueKeysWithValues: controls.map { ($0.key, $0.defaultValue) }) }
}

public struct TweakDeclaration: Equatable, Sendable {
  public var schema: TweakSchema?
  public var error: String?

  public init(schema: TweakSchema? = nil, error: String? = nil) {
    self.schema = schema
    self.error = error
  }
}

public enum Tweaks {
  static let limit = 32
  nonisolated(unsafe) static let keyPattern = /^[A-Za-z][A-Za-z0-9_-]{0,63}$/

  static func isText(_ value: String, max: Int = 512) -> Bool { value.utf16.count <= max }
  static func isNumber(_ value: Double) -> Bool { value.isFinite && abs(value) <= 1e9 }
  static func isColor(_ value: String) -> Bool { value.wholeMatch(of: /#[0-9A-Fa-f]{6}/) != nil }

  private static func text(_ value: JSONValue?, max: Int = 512) -> String? {
    guard let text = value?.string, isText(text, max: max) else { return nil }
    return text
  }

  public static func read(_ message: JSONValue?) -> TweakDeclaration {
    guard let message, message != .null else { return TweakDeclaration() }
    let entries = message["entries"]?.array?.compactMap { pair -> (String, JSONValue)? in
      guard let items = pair.array, items.count == 2, let key = items[0].string else { return nil }
      return (key, items[1])
    }
    return read(version: message["version"], entries: entries)
  }

  public static func read(version: JSONValue?, entries: [(String, JSONValue)]?) -> TweakDeclaration {
    let fail = { (message: String) in TweakDeclaration(schema: nil, error: message) }
    guard version == .number(1), let entries else { return fail("Expected version 1 and a controls object.") }
    guard entries.count <= limit else { return fail("Declare at most 32 parameters.") }
    var controls: [TweakControl] = []
    var keys = Set<String>()
    for (key, raw) in entries {
      let bad = { (message: String) in fail("Parameter \(String(key.prefix(64))): \(message)") }
      guard key.wholeMatch(of: keyPattern) != nil, !["constructor", "prototype"].contains(key) else { return bad("invalid key.") }
      guard keys.insert(key.lowercased()).inserted else { return bad("duplicate case-insensitive key.") }
      guard case .object(let object) = raw, let type = object["type"]?.string.flatMap(TweakControl.Kind.init(rawValue:)) else {
        return bad("unsupported type.")
      }
      if object["label"] != nil, text(object["label"], max: 128) == nil { return bad("label must be short text.") }
      if object["section"] != nil, text(object["section"], max: 128) == nil { return bad("section must be short text.") }
      var control = TweakControl(
        key: key,
        type: type,
        label: object["label"]?.string ?? key,
        defaultValue: .string(""),
        section: object["section"]?.string
      )
      if type == .number || type == .range {
        for field in ["min", "max", "step"] {
          guard let value = object[field] else { continue }
          guard let number = value.number, isNumber(number) else { return bad("\(field) must be a finite number.") }
          switch field {
          case "min": control.min = number
          case "max": control.max = number
          default: control.step = number
          }
        }
        if type == .range {
          guard control.min != nil, control.max != nil else { return bad("range needs min and max.") }
          control.step = control.step ?? 1
        }
        if let min = control.min, let max = control.max, min >= max { return bad("invalid bounds or step.") }
        if let step = control.step, step < 1e-6 { return bad("invalid bounds or step.") }
      }
      if type == .choice || (type == .color && object["options"] != nil) {
        guard let items = object["options"]?.array, (1...limit).contains(items.count) else { return bad("options must contain 1–32 choices.") }
        var options: [TweakOption] = []
        for item in items {
          var value: String?
          var label: String?
          switch item {
          case .string(let text):
            value = text
            label = text
          case .object(let option):
            value = option["value"]?.string
            label = option["label"].flatMap { $0 == .null ? nil : $0 } == nil ? value : option["label"]?.string
          default:
            break
          }
          guard let value, isText(value), let label, isText(label, max: 128), type != .color || isColor(value),
            !options.contains(where: { $0.value == value })
          else { return bad("invalid or duplicate option.") }
          options.append(TweakOption(value: value, label: label))
        }
        control.options = options
      }
      guard let fallback = TweakValue(object["default"]), control.accepts(fallback) else {
        return bad("default does not match its type, options or bounds.")
      }
      control.defaultValue = fallback
      controls.append(control)
    }
    return TweakDeclaration(schema: TweakSchema(controls: controls), error: nil)
  }

  public static func values(_ schema: TweakSchema, from input: JSONValue?) -> [String: TweakValue]? {
    guard case .object(let object)? = input, object.count == schema.controls.count else { return nil }
    var values: [String: TweakValue] = [:]
    for control in schema.controls {
      guard let value = TweakValue(object[control.key]), control.accepts(value) else { return nil }
      values[control.key] = value
    }
    return values
  }

  public static func reconcile(_ schema: TweakSchema, previous: [String: TweakValue] = [:], previousSchema: TweakSchema? = nil) -> [String: TweakValue] {
    Dictionary(uniqueKeysWithValues: schema.controls.map { control in
      let value = previous[control.key]
      let changed = previousSchema == nil || value != previousSchema?.control(control.key)?.defaultValue
      if changed, let value, control.accepts(value) { return (control.key, value) }
      return (control.key, control.defaultValue)
    })
  }

  public static func json(_ values: [String: TweakValue]) -> JSONValue { .object(values.mapValues(\.json)) }
}
