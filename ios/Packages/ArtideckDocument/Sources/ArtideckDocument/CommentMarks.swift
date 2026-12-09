import Lexical
import UIKit

enum CommentMarks {
  static func ranges(in text: NSString, spans: [String: NSRange], anchors: [DocumentAnchor]) -> [NSRange] {
    anchors.compactMap { anchor in
      guard !anchor.quote.isEmpty, let span = spans[anchor.blockId], span.location < text.length else { return nil }
      let bounded = NSRange(location: span.location, length: min(span.length, text.length - span.location))
      let found = text.range(of: anchor.quote, range: bounded)
      return found.location == NSNotFound ? nil : found
    }
  }
}

extension DocumentView {
  public func showComments(_ anchors: [DocumentAnchor]) {
    guard anchors != commentAnchors else { return }
    commentAnchors = anchors
    markComments()
  }

  func markComments() {
    let textView = lexicalView.textView
    guard let layout = textView.textLayoutManager, let content = layout.textContentManager else { return }
    layout.removeRenderingAttribute(.backgroundColor, for: content.documentRange)
    commentLayer.sublayers?.forEach { $0.removeFromSuperlayer() }
    guard !commentAnchors.isEmpty else { return }
    if commentLayer.superlayer == nil { textView.layer.addSublayer(commentLayer) }
    let inset = textView.textContainerInset
    let underline = DocumentPalette.commentUnderline.resolvedColor(with: traitCollection).cgColor
    var spans: [String: NSRange] = [:]
    try? editor.read {
      for block in Self.commentableBlocks() {
        guard let id = block.getStateString("blockId"), !id.isEmpty, let span = editor.textRange(of: block.key) else { continue }
        spans[id] = span
      }
    }
    let text = textView.textStorage.string as NSString
    for range in CommentMarks.ranges(in: text, spans: spans, anchors: commentAnchors) {
      guard
        let start = content.location(content.documentRange.location, offsetBy: range.location),
        let end = content.location(start, offsetBy: range.length),
        let marked = NSTextRange(location: start, end: end)
      else { continue }
      layout.addRenderingAttribute(.backgroundColor, value: DocumentPalette.commentMark, for: marked)
      layout.ensureLayout(for: marked)
      layout.enumerateTextSegments(in: marked, type: .standard, options: [.rangeNotRequired]) { _, frame, _, _ in
        let line = CALayer()
        line.backgroundColor = underline
        line.frame = CGRect(x: frame.minX + inset.left, y: frame.maxY + inset.top - 2, width: frame.width, height: 2)
        commentLayer.addSublayer(line)
        return true
      }
    }
  }
}
