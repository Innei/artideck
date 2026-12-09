import Lexical
import LexicalListPlugin
import UIKit

public struct DocumentAnchor: Equatable, Sendable {
  public let blockId: String
  public let quote: String

  public init(blockId: String, quote: String) {
    self.blockId = blockId
    self.quote = quote
  }
}

@MainActor
final class CommentMenu: NSObject, UITextViewDelegate {
  var title = ""
  var handler: ((DocumentAnchor) -> Void)?
  weak var view: DocumentView?

  func textView(_ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
    guard let handler, let anchor = view?.anchor(for: range) else { return nil }
    let comment = UIAction(title: title, image: UIImage(systemName: "text.bubble")) { [weak textView] _ in
      textView?.selectedRange = NSRange(location: range.location, length: 0)
      handler(anchor)
    }
    return UIMenu(children: [comment] + suggestedActions)
  }
}

extension DocumentView {
  public func enableComments(title: String, handler: @escaping (DocumentAnchor) -> Void) {
    commentMenu.title = title
    commentMenu.handler = handler
    commentMenu.view = self
    lexicalView.textView.delegate = commentMenu
  }

  public func blockIds() -> [String] {
    var ids: [String] = []
    try? editor.read {
      ids = Self.commentableBlocks().compactMap { block in
        block.getStateString("blockId").flatMap { $0.isEmpty ? nil : $0 }
      }
    }
    return ids
  }

  func anchor(for range: NSRange) -> DocumentAnchor? {
    let text = lexicalView.textView.textStorage.string as NSString
    var found: DocumentAnchor?
    try? editor.read {
      let containing = Self.commentableBlocks().filter { block in
        guard let span = editor.textRange(of: block.key) else { return false }
        return range.location >= span.location && range.location < NSMaxRange(span) || span.length == 0 && range.location == span.location
      }
      guard let block = containing.last, var span = editor.textRange(of: block.key) else { return }
      guard let id = block.getStateString("blockId"), !id.isEmpty else { return }
      if let nested = Self.nestedLists(of: block).first, let start = editor.textRange(of: nested.key)?.location {
        span.length = max(0, start - span.location)
      }
      let overlap = NSIntersectionRange(range, NSRange(location: span.location, length: min(span.length, text.length - span.location)))
      let quote = overlap.length > 0 ? text.substring(with: overlap) : ""
      found = DocumentAnchor(blockId: id, quote: quote.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    return found
  }

  public func blockText(_ id: String) -> String? {
    var text: String?
    try? editor.read {
      guard let block = Self.commentableBlocks().first(where: { $0.getStateString("blockId") == id }) else { return }
      if let item = block as? ListItemNode {
        text = item.getChildren().filter { !($0 is ListNode) }.map { $0.getTextContent() }.joined()
      } else {
        text = block.getTextContent()
      }
    }
    return text?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  @discardableResult
  public func scroll(toBlock id: String) -> Bool {
    var location: Int?
    try? editor.read {
      let block = Self.commentableBlocks().first { $0.getStateString("blockId") == id }
      location = block.flatMap { editor.textRange(of: $0.key)?.location }
    }
    guard let location else { return false }
    scroll(toOffset: location)
    return true
  }

  static func commentableBlocks() -> [Node] {
    var blocks: [Node] = []
    func items(of list: ListNode) {
      for case let item as ListItemNode in list.getChildren() {
        if let id = item.getStateString("blockId"), !id.isEmpty { blocks.append(item) }
        for nested in nestedLists(of: item) { items(of: nested) }
      }
    }
    for block in getRoot()?.getChildren() ?? [] {
      blocks.append(block)
      if let list = block as? ListNode { items(of: list) }
    }
    return blocks
  }

  static func nestedLists(of node: Node) -> [ListNode] {
    ((node as? ListItemNode)?.getChildren() ?? []).compactMap { $0 as? ListNode }
  }
}
