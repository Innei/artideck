@testable import ArtideckDocument
import Foundation
import Testing

struct CommentMarksTests {
  private let text = "第一段：同步链路。\n第二段：同步链路要不要跟随本机？\n" as NSString
  private var spans: [String: NSRange] {
    ["a": NSRange(location: 0, length: 10), "b": NSRange(location: 10, length: 17)]
  }

  @Test func marksTheQuoteInsideItsOwnBlock() {
    let ranges = CommentMarks.ranges(in: text, spans: spans, anchors: [DocumentAnchor(blockId: "b", quote: "同步链路")])
    #expect(ranges == [NSRange(location: 14, length: 4)])
  }

  @Test func skipsWholeBlockCommentsAndQuotesThatNoLongerMatch() {
    let ranges = CommentMarks.ranges(in: text, spans: spans, anchors: [
      DocumentAnchor(blockId: "a", quote: ""),
      DocumentAnchor(blockId: "a", quote: "改掉了"),
      DocumentAnchor(blockId: "gone", quote: "同步"),
    ])
    #expect(ranges.isEmpty)
  }

  @Test func clampsASpanThatRunsPastTheText() {
    let ranges = CommentMarks.ranges(in: text, spans: ["b": NSRange(location: 10, length: 400)], anchors: [DocumentAnchor(blockId: "b", quote: "本机")])
    #expect(ranges == [NSRange(location: 23, length: 2)])
  }
}
