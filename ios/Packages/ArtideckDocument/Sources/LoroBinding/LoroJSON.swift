import ArtideckKit
import Foundation
import Lexical
import Loro

public enum LoroBindingError: Error {
  case undecodable(String)
}

extension JSONValue {
  init(_ value: LoroValue) {
    switch value {
    case .null, .binary, .container: self = .null
    case .bool(let value): self = .bool(value)
    case .double(let value): self = .number(value)
    case .i64(let value): self = .number(Double(value))
    case .string(let value): self = .string(value)
    case .list(let value): self = .array(value.map(JSONValue.init))
    case .map(let value): self = .object(value.mapValues(JSONValue.init))
    }
  }

  var loro: LoroValue {
    switch self {
    case .null: .null
    case .bool(let value): .bool(value: value)
    case .number(let value): .double(value: value)
    case .string(let value): .string(value: value)
    case .array(let value): .list(value: value.map(\.loro))
    case .object(let value): .map(value: value.mapValues(\.loro))
    }
  }
}

enum NodeJSON {
  static let localKeys = ["textFormat", "textStyle"]

  static func encode(_ node: Node) throws -> JSONValue {
    try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(node))
  }

  static func decode(_ json: JSONValue) throws -> Node {
    let data = try JSONEncoder().encode([json])
    guard let node = try JSONDecoder().decode(SerializedNodeArray.self, from: data).nodeArray.first else {
      throw LoroBindingError.undecodable(json["type"]?.string ?? "")
    }
    return node
  }

  static func isTextLike(_ props: [String: JSONValue]) -> Bool {
    props["format"]?.number != nil && props["detail"]?.number != nil && props["mode"] != nil
  }

  static func canonical(_ json: JSONValue) -> JSONValue {
    switch json {
    case .array(let items):
      return .array(items.map(canonical))
    case .object(var fields):
      if case .array(let children) = fields["children"] {
        for key in localKeys { fields[key] = nil }
        fields["children"] = children.isEmpty ? nil : .array(children.map(canonical))
      }
      return .object(fields.mapValues { $0.object == nil ? $0 : canonical($0) })
    default:
      return json
    }
  }
}

func transformOffset(_ previous: String, _ next: String, _ offset: Int) -> Int {
  let before = Array(previous.utf16)
  let after = Array(next.utf16)
  let limit = min(before.count, after.count)
  var prefix = 0
  while prefix < limit, before[prefix] == after[prefix] { prefix += 1 }
  var suffix = 0
  while suffix < limit - prefix, before[before.count - 1 - suffix] == after[after.count - 1 - suffix] { suffix += 1 }
  if offset <= prefix { return offset }
  if offset >= before.count - suffix { return offset + after.count - before.count }
  return after.count - suffix
}
