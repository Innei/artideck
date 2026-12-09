@testable import ArtideckDocument
import ArtideckKit
import Foundation
import Testing

@MainActor
struct HorizontalRuleTests {
  @Test func aDocumentWithAHorizontalRuleOpens() throws {
    let json = #"{"root":{"type":"root","version":1,"children":[{"type":"paragraph","version":1,"children":[{"type":"text","version":1,"text":"above"}]},{"type":"horizontalrule","version":1},{"type":"paragraph","version":1,"children":[{"type":"text","version":1,"text":"below"}]}]}}"#
    let state = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
    let view = DocumentView(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
    try view.load(state, contentBase: nil)
    view.layoutIfNeeded()
  }
}
