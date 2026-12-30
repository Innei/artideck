import Foundation

/// Lexical text formats, by the bits a text node's `format` carries.
public struct RichFormat: OptionSet, Equatable, Sendable {
  public let rawValue: Int
  public init(rawValue: Int) { self.rawValue = rawValue }

  public static let bold = RichFormat(rawValue: 1)
  public static let italic = RichFormat(rawValue: 2)
  public static let strikethrough = RichFormat(rawValue: 4)
  public static let underline = RichFormat(rawValue: 8)
  public static let code = RichFormat(rawValue: 16)
  public static let subscriptText = RichFormat(rawValue: 32)
  public static let superscriptText = RichFormat(rawValue: 64)
  public static let highlight = RichFormat(rawValue: 128)
}

public indirect enum RichInline: Equatable, Sendable {
  /// Text with its formats and, from `<span color bg>`, the hex colour or background it was given.
  case text(String, RichFormat, color: String? = nil, background: String? = nil)
  case link(URL, [RichInline])
  case lineBreak
  /// A reference chip to another artifact: its id, shown by name where known.
  case ref(String)
}

public struct RichListItem: Equatable, Sendable {
  public let checked: Bool?
  public let inlines: [RichInline]
  public let children: [RichList]
}

public struct RichList: Equatable, Sendable {
  public enum Kind: Equatable, Sendable { case bullet, number, check }
  public let kind: Kind
  public let start: Int
  public let items: [RichListItem]
}

public struct RichCell: Equatable, Sendable {
  public let header: Bool
  public let blocks: [RichBlock]
}

public struct RichStep: Equatable, Sendable {
  public let title: String
  public let blocks: [RichBlock]
}

/// What a verify report's rich evidence holds, read from its Lexical state without an editor.
public indirect enum RichBlock: Equatable, Sendable {
  case paragraph([RichInline])
  case heading(level: Int, [RichInline])
  case list(RichList)
  case table([[RichCell]])
  case code(language: String?, text: String)
  case image(src: String, alt: String, caption: String?)
  case alert(kind: String, blocks: [RichBlock])
  case details(summary: String, open: Bool, blocks: [RichBlock])
  case steps([RichStep])
  case quote([RichBlock])
  case rule
  /// A block this reader does not draw: its text, so nothing is lost, and the web page has the rest.
  case unsupported(type: String, text: String)
}

public enum RichBlocks {
  public static func parse(_ state: JSONValue) -> [RichBlock] {
    blocks(state["root"]?["children"]?.array ?? [])
  }

  /// Inline nodes found where blocks belong (a table cell's text, say) read as one paragraph per run.
  static func blocks(_ nodes: [JSONValue]) -> [RichBlock] {
    var out: [RichBlock] = []
    var run: [JSONValue] = []
    func flush() {
      if !run.isEmpty { out.append(.paragraph(inlines(run))) }
      run = []
    }
    for node in nodes {
      if let type = node["type"]?.string, inlineTypes.contains(type) {
        run.append(node)
      } else {
        flush()
        if let block = block(node) { out.append(block) }
      }
    }
    flush()
    return out
  }

  private static let inlineTypes: Set<String> = ["text", "linebreak", "link", "autolink", "ref", "katex-inline", "footnote", "mention"]

  private static func block(_ node: JSONValue) -> RichBlock? {
    let children = node["children"]?.array ?? []
    switch node["type"]?.string {
    case "paragraph": return .paragraph(inlines(children))
    case "heading":
      let level = Int(node["tag"]?.string?.dropFirst() ?? "2") ?? 2
      return .heading(level: level, inlines(children))
    case "list": return .list(list(node))
    case "table":
      return .table(children.map { row in
        (row["children"]?.array ?? []).map { cell in
          RichCell(header: (cell["headerState"]?.number ?? 0) != 0, blocks: blocks(cell["children"]?.array ?? []))
        }
      })
    case "code-block": return .code(language: node["language"]?.string, text: node["code"]?.string ?? "")
    case "image":
      return .image(src: node["src"]?.string ?? "", alt: node["altText"]?.string ?? "", caption: node["caption"]?.string.flatMap { $0.isEmpty ? nil : $0 })
    case "alert-quote": return .alert(kind: node["alertType"]?.string ?? "note", blocks: parse(node["content"] ?? .null))
    case "details": return .details(summary: node["summary"]?.string ?? "", open: node["open"]?.bool ?? false, blocks: blocks(children))
    case "steps":
      return .steps((node["steps"]?.array ?? []).map { RichStep(title: $0["title"]?.string ?? "", blocks: parse($0["content"] ?? .null)) })
    case "quote": return .quote(blocks(children))
    case "horizontalrule": return .rule
    case nil: return nil
    case let other?: return .unsupported(type: other, text: plainText(node))
    }
  }

  private static func list(_ node: JSONValue) -> RichList {
    let kind: RichList.Kind = switch node["listType"]?.string {
    case "number": .number
    case "check": .check
    default: .bullet
    }
    let items = (node["children"]?.array ?? []).map { item -> RichListItem in
      let children = item["children"]?.array ?? []
      return RichListItem(
        checked: kind == .check ? (item["checked"]?.bool ?? false) : nil,
        inlines: inlines(children.filter { $0["type"]?.string != "list" }),
        children: children.filter { $0["type"]?.string == "list" }.map(list)
      )
    }
    return RichList(kind: kind, start: Int(node["start"]?.number ?? 1), items: items)
  }

  private static func inlines(_ nodes: [JSONValue]) -> [RichInline] {
    nodes.compactMap { node in
      switch node["type"]?.string {
      case "text":
        let style = node["style"]?.string ?? ""
        return .text(
          node["text"]?.string ?? "",
          RichFormat(rawValue: Int(node["format"]?.number ?? 0)),
          color: hex(in: declaration("color", of: style)),
          background: hex(in: declaration("background-color", of: style))
        )
      case "linebreak": return .lineBreak
      case "link", "autolink":
        guard let url = node["url"]?.string.flatMap(URL.init(string:)) else { return .text(plainText(node), []) }
        return .link(url, inlines(node["children"]?.array ?? []))
      case "ref": return .ref(node["to"]?.string ?? node["document"]?.string ?? "")
      default:
        let text = plainText(node)
        return text.isEmpty ? nil : .text(text, [])
      }
    }
  }

  /// One declaration's value from an inline style.
  static func declaration(_ name: String, of style: String) -> String? {
    for part in style.split(separator: ";") {
      let pair = part.split(separator: ":", maxSplits: 1)
      guard pair.count == 2, pair[0].trimmingCharacters(in: .whitespaces).lowercased() == name else { continue }
      return pair[1].trimmingCharacters(in: .whitespaces)
    }
    return nil
  }

  /// The colour a value names: a hex colour, or the hue of a preset (`color-mix(in oklab, #hex 75%, …)`).
  static func hex(in value: String?) -> String? {
    guard let value, let match = value.firstMatch(of: /#[0-9a-fA-F]{3,8}\b/) else { return nil }
    return String(match.output)
  }

  /// Every string a node carries, children first: what is left of a block or inline this reader does not draw.
  static func plainText(_ node: JSONValue) -> String {
    if let text = node["text"]?.string { return text }
    if let children = node["children"]?.array { return children.map(plainText).joined() }
    for key in ["code", "diagram", "equation", "intent", "summary"] {
      if let value = node[key]?.string { return value }
    }
    return ""
  }
}
