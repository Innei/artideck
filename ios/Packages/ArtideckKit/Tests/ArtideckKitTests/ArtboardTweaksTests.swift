@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardTweaksTests {
  private let expected: JSONValue

  init() throws {
    expected = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard-tweaks.json"))
  }

  private static func entries(_ value: JSONValue?) -> [(String, JSONValue)] {
    (value?.array ?? []).compactMap { pair in
      guard let items = pair.array, items.count == 2, let key = items[0].string else { return nil }
      return (key, items[1])
    }
  }

  private static func declare(_ value: JSONValue?) -> TweakDeclaration {
    Tweaks.read(["version": 1, "entries": .array(entries(value).map { .array([.string($0.0), $0.1]) })])
  }

  private static func values(_ value: JSONValue?) -> [String: TweakValue] {
    (value?.object ?? [:]).compactMapValues { TweakValue($0) }
  }

  @Test func readsADeclarationInTheOrderTheBoardWroteIt() throws {
    let good = try #require(expected["good"])
    let declared = Self.declare(good["entries"])
    let schema = try #require(declared.schema)
    #expect(declared.error == nil)
    #expect(schema.controls.map(\.key) == Self.entries(good["entries"]).map(\.0))
    let web = try #require(good["result"]?["schema"]?["controls"]?.object)
    #expect(schema.controls.count == web.count)
    for control in schema.controls { #expect(control.json == web[control.key], "\(control.key)") }
  }

  @Test func refusesDeclarationsWithTheWebsMessages() throws {
    for item in expected["bad"]?.array ?? [] {
      let declared = Self.declare(item["entries"])
      #expect(declared.schema == nil)
      #expect(declared.error == item["result"]?["error"]?.string)
    }
    let many = Self.declare(expected["many"]?["entries"])
    #expect(many.error == expected["many"]?["result"]?["error"]?.string)
    #expect(Tweaks.read(nil) == TweakDeclaration())
    #expect(Tweaks.read(.null) == TweakDeclaration())
    #expect(Tweaks.read(["version": 2, "entries": []]).error == "Expected version 1 and a controls object.")
    #expect(Tweaks.read(["version": 1]).error == "Expected version 1 and a controls object.")
  }

  @Test func acceptsOnlyCompleteValidValues() throws {
    let good = Self.declare(expected["good"]?["entries"])
    let schema = try #require(good.schema)
    for item in expected["values"]?.array ?? [] {
      let mine = Tweaks.values(schema, from: item["input"])
      if item["read"] == .null {
        #expect(mine == nil, "\(String(describing: item["input"]))")
      } else {
        #expect(mine == Self.values(item["read"]))
      }
    }
  }

  @Test func keepsChangedValuesWhenTheBoardRedeclares() throws {
    let good = Self.declare(expected["good"]?["entries"])
    let schema = try #require(good.schema)
    let redeclared = Self.declare(expected["changedEntries"])
    let changed = try #require(redeclared.schema)
    for item in expected["reconcile"]?.array ?? [] {
      let previousSchema = item["withPreviousSchema"]?.bool == true ? schema : nil
      let mine = Tweaks.reconcile(changed, previous: Self.values(item["previous"]), previousSchema: previousSchema)
      #expect(mine == Self.values(item["result"]))
    }
  }
}
