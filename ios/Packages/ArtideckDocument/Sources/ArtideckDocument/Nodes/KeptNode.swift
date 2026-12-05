import ArtideckKit
import Foundation
import Lexical
import UIKit

public class KeptNode: DecoratorNode {
  public private(set) var fields: [String: JSONValue] = [:]

  public required init(_ key: NodeKey?) {
    super.init(key)
  }

  required init(fields: [String: JSONValue], key: NodeKey?) {
    super.init(key)
    self.fields = fields
  }

  public required init(from decoder: Decoder) throws {
    let fields = try NodeFields.decode(from: decoder)
    try super.init(from: decoder)
    self.fields = fields
  }

  override public func encode(to encoder: Encoder) throws {
    try super.encode(to: encoder)
    try NodeFields.encode(fields, to: encoder)
  }

  override public func clone() -> Self {
    Self(fields: fields, key: key)
  }

  public var isBlock: Bool { Self.block }
  class var block: Bool { true }

  var snapshot: KeptSnapshot {
    KeptSnapshot(key: key, type: type.rawValue, version: version, fields: fields, block: isBlock)
  }

  override public func createView() -> UIView {
    let snapshot = snapshot
    return MainActor.assumeIsolated { KeptViews.make(snapshot) }
  }

  override public func decorate(view: UIView) {
    let snapshot = snapshot
    MainActor.assumeIsolated { KeptViews.decorate(view, snapshot, state: getActiveEditor().flatMap(BlockState.of)) }
  }

  override public func baselineOffsetForDecoratorView(attributes: [NSAttributedString.Key: Any]) -> CGFloat {
    guard !isBlock, type.rawValue != "footnote" else { return 0 }
    return (attributes[.font] as? UIFont ?? .systemFont(ofSize: 17)).descender
  }

  override public func sizeForDecoratorView(textViewWidth: CGFloat, attributes: [NSAttributedString.Key: Any]) -> CGSize {
    let snapshot = snapshot
    let font = attributes[.font] as? UIFont ?? .systemFont(ofSize: 17)
    return MainActor.assumeIsolated {
      KeptViews.size(snapshot, width: textViewWidth, font: font, state: getActiveEditor().flatMap(BlockState.of))
    }
  }
}

struct KeptSnapshot: @unchecked Sendable {
  let key: NodeKey
  let type: String
  let version: Int
  let fields: [String: JSONValue]
  let block: Bool

  subscript(_ name: String) -> JSONValue? { fields[name] }

  var json: JSONValue {
    .object(fields.merging(["type": .string(type), "version": .number(Double(version))]) { _, base in base })
  }
}

final class TableNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "table") }
}

final class AlertNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "alert-quote") }
}

final class DetailsNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "details") }
}

final class StepsNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "steps") }
}

final class FootnoteSectionNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "footnote-section") }
}

final class PendingNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "pending") }
}

final class MermaidNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "mermaid") }
}

final class MathBlockNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "katex-block") }
}

final class ChartNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "chart") }
}

final class DynamicNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "dynamic") }
}

final class MathInlineNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "katex-inline") }
  override class var block: Bool { false }
}

final class FootnoteNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "footnote") }
  override class var block: Bool { false }
}

final class AskNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "ask") }
  override class var block: Bool { false }
}

final class RefNode: KeptNode {
  override class func getType() -> NodeType { NodeType(rawValue: "ref") }
  override public var isBlock: Bool { fields["embed"]?.string == "true" }
}

enum KeptNodes {
  static let all: [KeptNode.Type] = [
    TableNode.self, AlertNode.self, DetailsNode.self, StepsNode.self, FootnoteSectionNode.self, PendingNode.self,
    MermaidNode.self, MathBlockNode.self, ChartNode.self, DynamicNode.self,
    MathInlineNode.self, FootnoteNode.self, AskNode.self, RefNode.self,
  ]

  static let types: Set<String> = Set(all.map { $0.getType().rawValue })
}
