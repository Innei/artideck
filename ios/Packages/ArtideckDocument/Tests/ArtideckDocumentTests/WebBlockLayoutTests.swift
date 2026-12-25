import ArtideckKit
@testable import ArtideckDocument
import Lexical
import Testing
import UIKit
import WebKit

@MainActor
struct WebBlockLayoutTests {
  @Test(arguments: ["mermaid", "whiteboard"], [false, true])
  func embeddedBlocksCanLayOutBeforeReceivingTheirDocumentSize(kind: String, withPage: Bool) throws {
    let view = WebBlockView(frame: .zero)
    let editor = Editor(editorConfig: EditorConfig(theme: Theme(), plugins: []))
    let state = BlockState(editor: editor)
    if withPage {
      state.page = BlockPage(url: try #require(URL(string: "about:blank")), artifactID: "test",
        contentBase: nil, dataStore: .nonPersistent())
    }
    let node = KeptSnapshot(key: "1", type: kind == "whiteboard" ? "ref" : kind, version: 1,
      fields: kind == "whiteboard" ? ["whiteboard": .string("test")] : [:], block: true)
    view.show(node, state: state)
    for size in [CGSize.zero, CGSize(width: 1, height: 1), CGSize(width: 40, height: 16), CGSize(width: 390, height: 236), .zero] {
      view.frame = CGRect(origin: .zero, size: size)
      view.setNeedsLayout()
      view.layoutIfNeeded()
      for child in view.subviews {
        #expect(child.layer.bounds.width.isFinite)
        #expect(child.layer.bounds.height.isFinite)
        #expect(child.layer.bounds.width >= 0)
        #expect(child.layer.bounds.height >= 0)
        #expect(child.layer.position.x.isFinite)
        #expect(child.layer.position.y.isFinite)
      }
      if size.width == 390 {
        let placeholder = try #require(view.subviews.first { $0.backgroundColor == DocumentPalette.surface })
        #expect(placeholder.frame.width > 0)
        #expect(placeholder.frame.height > 0)
        if withPage {
          let web = try #require(view.subviews.compactMap { $0 as? WKWebView }.first)
          #expect(web.frame == placeholder.frame)
        }
      }
    }
  }
}
