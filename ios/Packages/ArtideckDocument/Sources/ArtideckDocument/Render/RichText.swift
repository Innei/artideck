import ArtideckKit
import Foundation
import UIKit

struct TextStyle {
  var size: CGFloat = 15
  var color: UIColor = DocumentPalette.text
  var weight: UIFont.Weight = .regular
}

enum RichText {
  private enum Format {
    static let bold = 1
    static let italic = 2
    static let strikethrough = 4
    static let underline = 8
    static let code = 16
    static let subscript_ = 32
    static let superscript = 64
    static let highlight = 128
  }

  static func blocks(_ nodes: [JSONValue], style: TextStyle = TextStyle()) -> NSAttributedString {
    let out = NSMutableAttributedString()
    for (index, node) in nodes.enumerated() {
      if index > 0 { out.append(NSAttributedString(string: "\n", attributes: base(style))) }
      out.append(block(node, style: style, depth: 0))
    }
    return out
  }

  static func state(_ state: JSONValue?, style: TextStyle = TextStyle()) -> NSAttributedString {
    blocks(state?["root"]?["children"]?.array ?? [], style: style)
  }

  static func inline(_ nodes: [JSONValue], style: TextStyle = TextStyle()) -> NSAttributedString {
    let out = NSMutableAttributedString()
    for node in nodes { out.append(inlineNode(node, style: style)) }
    return out
  }

  static func plain(_ nodes: [JSONValue]) -> String {
    nodes.map { node in
      node["text"]?.string ?? node["equation"]?.string ?? plain(node["children"]?.array ?? [])
    }.joined()
  }

  private static func base(_ style: TextStyle) -> [NSAttributedString.Key: Any] {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = 3
    paragraph.paragraphSpacing = 6
    return [.font: UIFont.scaled(style.size, style.weight), .foregroundColor: style.color, .paragraphStyle: paragraph]
  }

  private static func block(_ node: JSONValue, style: TextStyle, depth: Int) -> NSAttributedString {
    let children = node["children"]?.array ?? []
    switch node["type"]?.string {
    case "heading":
      var heading = style
      heading.weight = .semibold
      heading.size = style.size + (node["tag"]?.string == "h1" ? 5 : node["tag"]?.string == "h2" ? 3 : 1)
      return inline(children, style: heading)
    case "quote":
      var quote = style
      quote.color = DocumentPalette.textSecondary
      return inline(children, style: quote)
    case "list":
      let numbered = node["listType"]?.string == "number"
      let start = Int(node["start"]?.number ?? 1)
      let out = NSMutableAttributedString()
      for (index, item) in children.enumerated() {
        if index > 0 { out.append(NSAttributedString(string: "\n", attributes: base(style))) }
        let nested = item["children"]?.array ?? []
        if nested.count == 1, nested[0]["type"]?.string == "list" {
          out.append(block(nested[0], style: style, depth: depth + 1))
          continue
        }
        let marker = numbered ? "\(start + index). " : node["listType"]?.string == "check" ? (item["checked"]?.bool == true ? "☑︎ " : "☐ ") : "• "
        let line = NSMutableAttributedString(string: marker, attributes: base(style))
        line.append(inline(nested, style: style))
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 3
        paragraph.paragraphSpacing = 4
        paragraph.firstLineHeadIndent = CGFloat(depth) * 16
        paragraph.headIndent = CGFloat(depth) * 16 + 16
        line.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: line.length))
        out.append(line)
      }
      return out
    case "code-block":
      return NSAttributedString(string: node["code"]?.string ?? "", attributes: [
        .font: UIFont.scaled(style.size - 2, .regular, .monospaced), .foregroundColor: style.color,
      ])
    default:
      return inline(children.isEmpty ? [node] : children, style: style)
    }
  }

  private static func inlineNode(_ node: JSONValue, style: TextStyle) -> NSAttributedString {
    switch node["type"]?.string {
    case "text", "code-highlight":
      return text(node["text"]?.string ?? "", format: Int(node["format"]?.number ?? 0), style: style)
    case "linebreak":
      return NSAttributedString(string: "\n", attributes: base(style))
    case "link", "autolink":
      let out = NSMutableAttributedString(attributedString: inline(node["children"]?.array ?? [], style: style))
      out.addAttribute(.foregroundColor, value: DocumentPalette.accent, range: NSRange(location: 0, length: out.length))
      if let url = node["url"]?.string.flatMap(URL.init(string:)) {
        out.addAttribute(.link, value: url, range: NSRange(location: 0, length: out.length))
      }
      return out
    case "katex-inline":
      return text(node["equation"]?.string ?? "", format: Format.code, style: style)
    case "footnote":
      var mark = base(style)
      mark[.foregroundColor] = DocumentPalette.accent
      mark[.font] = UIFont.scaled(style.size * 0.75, .medium)
      mark[.baselineOffset] = style.size * 0.3
      return NSAttributedString(string: node["identifier"]?.string ?? "", attributes: mark)
    case "ref":
      var chip = base(style)
      chip[.foregroundColor] = DocumentPalette.accent
      return NSAttributedString(string: InlineLabels.ref(node), attributes: chip)
    case "ask":
      return NSAttributedString(string: InlineLabels.ask(node), attributes: base(style))
    default:
      if let children = node["children"]?.array { return inline(children, style: style) }
      return NSAttributedString(string: node["text"]?.string ?? "", attributes: base(style))
    }
  }

  private static func text(_ string: String, format: Int, style: TextStyle) -> NSAttributedString {
    var attributes = base(style)
    var traits: UIFontDescriptor.SymbolicTraits = []
    var weight = style.weight
    if format & Format.bold != 0 { weight = .semibold }
    if format & Format.italic != 0 { traits.insert(.traitItalic) }
    var font = UIFont.scaled(style.size, weight)
    if format & Format.code != 0 {
      font = .scaled(style.size - 1, weight, .monospaced)
      attributes[.backgroundColor] = DocumentPalette.fill
    }
    if !traits.isEmpty, let descriptor = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(traits)) {
      font = UIFont(descriptor: descriptor, size: font.pointSize)
    }
    if format & (Format.subscript_ | Format.superscript) != 0 {
      font = font.withSize(style.size * 0.75)
      attributes[.baselineOffset] = format & Format.superscript != 0 ? style.size * 0.3 : -style.size * 0.15
    }
    attributes[.font] = font
    if format & Format.strikethrough != 0 { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
    if format & Format.underline != 0 { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
    if format & Format.highlight != 0 { attributes[.backgroundColor] = UIColor.systemYellow.withAlphaComponent(0.3) }
    return NSAttributedString(string: string, attributes: attributes)
  }
}

enum InlineLabels {
  static let kinds = ["document", "html", "artboard", "whiteboard", "slides", "verify", "report", "storyboard"]
  static let subTargets = ["block", "group", "board", "frame", "page", "slide"]

  static func ref(_ node: JSONValue, title: String? = nil) -> String {
    if let label = node["label"]?.string, !label.isEmpty { return label }
    let slug = title.flatMap { $0.isEmpty ? nil : $0 } ?? kinds.lazy.compactMap { node[$0]?.string }.first ?? ""
    let sub = subTargets.lazy.compactMap { node[$0]?.string }.first
    return [slug, sub].compactMap { $0 }.joined(separator: " · ")
  }

  static func refSymbol(_ node: JSONValue) -> String {
    if node["block"]?.string != nil { return "paragraphsign" }
    switch kinds.first(where: { node[$0]?.string != nil }) {
    case "html": return "globe"
    case "artboard": return "rectangle.3.group"
    case "whiteboard": return "scribble.variable"
    case "slides": return "play.rectangle"
    case "verify": return "checkmark.seal"
    case "report": return "chart.bar"
    case "storyboard": return "film"
    default: return "doc.text"
    }
  }

  static func verifySymbol(_ verify: RefInfo.Verify) -> String {
    switch verify {
    case .pass: "checkmark.circle.fill"
    case .reject: "xmark.circle.fill"
    case .pending: "clock"
    }
  }

  static func verifyColor(_ verify: RefInfo.Verify) -> UIColor {
    switch verify {
    case .pass: AlertBlockView.Kind.tip.color
    case .reject: AlertBlockView.Kind.caution.color
    case .pending: DocumentPalette.textTertiary
    }
  }

  static func refURL(_ node: JSONValue) -> URL? {
    guard let to = node["to"]?.string, !to.isEmpty,
      var components = URLComponents(url: Cloud.origin.appending(path: "a/\(to)"), resolvingAgainstBaseURL: false)
    else { return nil }
    let items = subTargets.compactMap { name in node[name]?.string.map { URLQueryItem(name: name, value: $0) } }
    if !items.isEmpty { components.queryItems = items }
    return components.url
  }

  static func ask(_ node: JSONValue) -> String {
    let options = node["options"]?.array ?? []
    let labels = options.compactMap { $0["label"]?.string }
    if labels.isEmpty { return node["placeholder"]?.string ?? String(localized: "document.ask.open", bundle: .module) }
    let recommended = recommendedPicks(node).compactMap { pick in
      options.first { $0["value"]?.string == pick }?["label"]?.string
    }
    return recommended.isEmpty ? labels.joined(separator: " / ") : recommended.joined(separator: " + ")
  }

  private static func recommendedPicks(_ node: JSONValue) -> [String] {
    guard let recommend = node["recommend"]?.string, !recommend.isEmpty else { return [] }
    guard node["combine"]?.array != nil else { return [recommend] }
    return recommend.split(whereSeparator: \.isWhitespace).map(String.init)
  }
}
