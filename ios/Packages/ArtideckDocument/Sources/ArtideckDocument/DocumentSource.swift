import ArtideckKit
import Foundation

enum DocumentSource {
  static let native: Set<String> = [
    "root", "paragraph", "heading", "quote", "text", "linebreak", "tab",
    "list", "listitem", "link", "autolink", "code", "code-highlight",
    "code-block", "horizontalrule", "image",
  ]

  static func prepare(_ state: JSONValue, contentBase: URL?) -> JSONValue {
    guard case .object(var top) = state, let root = top["root"] else { return state }
    top["root"] = walk(root, parent: nil, contentBase: contentBase)
    return .object(top)
  }

  static func restore(_ state: JSONValue) -> JSONValue {
    guard case .object(var top) = state, let root = top["root"] else { return state }
    top["root"] = unwrap(root)
    return .object(top)
  }

  static func prepareNode(_ node: JSONValue, parent: String?, contentBase: URL?) -> JSONValue {
    walk(node, parent: parent, contentBase: contentBase)
  }

  static func restoreNode(_ node: JSONValue) -> JSONValue {
    unwrap(node)
  }

  private static func walk(_ node: JSONValue, parent: String?, contentBase: URL?) -> JSONValue {
    guard case .object(var fields) = node, let type = fields["type"]?.string else { return node }
    if KeptNodes.types.contains(type) { return node }
    guard native.contains(type) else {
      return .object([
        "type": .string("artideck-opaque"),
        "version": .number(1),
        "original": node,
        "block": .bool(parent == "root"),
      ])
    }
    if type == "image", let src = fields["src"]?.string, let resolved = URL(string: src, relativeTo: contentBase)?.absoluteURL {
      fields[ImageNode.resolvedKey] = .string(resolved.absoluteString)
    }
    if case .array(let children) = fields["children"] {
      fields["children"] = .array(children.map { walk($0, parent: type, contentBase: contentBase) })
    }
    return .object(fields)
  }

  private static func unwrap(_ node: JSONValue) -> JSONValue {
    guard case .object(var fields) = node else { return node }
    if fields["type"]?.string == "artideck-opaque" { return fields["original"] ?? node }
    if case .array(let children) = fields["children"] {
      fields["children"] = .array(children.map(unwrap))
    }
    return .object(fields)
  }
}
