@testable import ArtideckKit
import Foundation
import Testing

/// Two design rounds and the page that verifies them, the way agents leave a finished artboard:
/// the design page is still the active one and the focus is on the verify group.
@MainActor
struct ArtboardOpeningTests {
  private func payload(focus: String?) throws -> ArtboardPayload {
    let focus = focus.map { #""focus": { "target": "\#($0)" },"# } ?? ""
    let json = #"""
    {
      "canvas": {
        \#(focus)
        "activePage": "r2",
        "pages": [{ "id": "r1", "name": "Round 1" }, { "id": "r2", "name": "Round 2" }, { "id": "verify", "name": "Verify" }],
        "boards": {
          "a": { "file": "pages/a.html", "page": "r1", "x": 0, "y": 100, "w": 400, "h": 300 },
          "b": { "file": "pages/b.html", "page": "r2", "x": 0, "y": 100, "w": 400, "h": 300 },
          "shot": { "type": "image", "src": "pages/shot.png", "page": "verify", "x": 0, "y": 100, "w": 400, "h": 300 }
        },
        "groups": {
          "layout": { "title": "Layout", "boards": ["b"], "choose": true },
          "v-layout": { "title": "Does it match?", "boards": ["shot"], "verify": true }
        },
        "notes": { "r1-title": { "kind": "title", "page": "r1", "text": "First round" } }
      },
      "layout": {
        "pages": {
          "r1": { "groups": {}, "notes": { "r1-title": { "x": 0, "y": 0, "w": 400, "h": 40 } } },
          "r2": { "groups": { "layout": { "x": 0, "y": 80, "w": 400, "h": 340 } }, "notes": {} },
          "verify": { "groups": { "v-layout": { "x": 0, "y": 80, "w": 400, "h": 340 } }, "notes": {} }
        }
      }
    }
    """#
    return try #require(ArtboardPayload(json: JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))))
  }

  @Test(arguments: [("v-layout", "verify"), ("shot", "verify"), ("r1-title", "r1"), ("layout", "r2"), ("gone", "r2")])
  func opensOnThePageOfTheFocus(focus: String, page: String) throws {
    #expect(ArtboardStore.openingPage(try payload(focus: focus), target: [:]) == page)
  }

  @Test func withoutAFocusOpensOnTheActivePage() throws {
    #expect(ArtboardStore.openingPage(try payload(focus: nil), target: [:]) == "r2")
  }

  @Test(arguments: [("group", "v-layout", "verify"), ("board", "shot", "verify"), ("page", "r1", "r1"), ("group", "gone", "r1"), ("page", "gone", "r1")])
  func whatTheLinkNamesComesBeforeTheFocus(key: String, value: String, page: String) throws {
    #expect(ArtboardStore.openingPage(try payload(focus: "a"), target: [key: value]) == page)
  }

  @Test func theVerifyGroupIsTheFirstQuestionShown() throws {
    let payload = try payload(focus: "v-layout")
    let model = ArtboardModel(payload: payload, page: ArtboardStore.openingPage(payload, target: [:]), threads: [], stale: [], otherTitle: "Other")
    #expect(model.startBoard(focus: payload.canvas.focus) == "shot")
  }
}
