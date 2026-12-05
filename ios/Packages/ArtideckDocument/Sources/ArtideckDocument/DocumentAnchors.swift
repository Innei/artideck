import Lexical
import UIKit

public struct DocumentAnchor: Equatable, Sendable {
  public let blockId: String
  public let quote: String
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
      for block in getRoot()?.getChildren() ?? [] {
        if let id = block.getStateString("blockId"), !id.isEmpty { ids.append(id) }
      }
    }
    return ids
  }

  func anchor(for range: NSRange) -> DocumentAnchor? {
    let text = lexicalView.textView.textStorage.string as NSString
    var found: DocumentAnchor?
    try? editor.read {
      for block in getRoot()?.getChildren() ?? [] {
        guard let span = editor.textRange(of: block.key), range.location >= span.location, range.location < NSMaxRange(span) || span.length == 0 && range.location == span.location else { continue }
        guard let id = block.getStateString("blockId"), !id.isEmpty else { return }
        let overlap = NSIntersectionRange(range, NSRange(location: span.location, length: min(span.length, text.length - span.location)))
        let quote = overlap.length > 0 ? text.substring(with: overlap) : ""
        found = DocumentAnchor(blockId: id, quote: quote.trimmingCharacters(in: .whitespacesAndNewlines))
        return
      }
    }
    return found
  }

  public func blockText(_ id: String) -> String? {
    var text: String?
    try? editor.read {
      text = getRoot()?.getChildren().first { $0.getStateString("blockId") == id }?.getTextContent()
    }
    return text?.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  @discardableResult
  public func scroll(toBlock id: String) -> Bool {
    var location: Int?
    try? editor.read {
      let block = getRoot()?.getChildren().first { $0.getStateString("blockId") == id }
      location = block.flatMap { editor.textRange(of: $0.key)?.location }
    }
    guard let location else { return false }
    scroll(toOffset: location)
    return true
  }
}
