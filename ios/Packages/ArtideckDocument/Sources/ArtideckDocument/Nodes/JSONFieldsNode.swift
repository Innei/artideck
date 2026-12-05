import ArtideckKit
import Foundation

struct FieldKey: CodingKey {
  let stringValue: String
  var intValue: Int? { nil }

  init(_ name: String) {
    stringValue = name
  }

  init?(stringValue: String) {
    self.stringValue = stringValue
  }

  init?(intValue: Int) {
    nil
  }
}

enum NodeFields {
  static let base: Set<String> = ["type", "version", "$"]

  static func decode(from decoder: Decoder, dropping hidden: Set<String> = []) throws -> [String: JSONValue] {
    let container = try decoder.container(keyedBy: FieldKey.self)
    var fields: [String: JSONValue] = [:]
    for key in container.allKeys where !base.contains(key.stringValue) && !hidden.contains(key.stringValue) {
      fields[key.stringValue] = try container.decode(JSONValue.self, forKey: key)
    }
    return fields
  }

  static func encode(_ fields: [String: JSONValue], to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: FieldKey.self)
    for (name, value) in fields {
      try container.encode(value, forKey: FieldKey(name))
    }
  }
}
