@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardFlowTests {
  private let canvas: CanvasSpec

  init() throws {
    let json = """
    {
      "version": 1,
      "pages": [{ "id": "flow", "name": "Flow" }, { "id": "other", "name": "Other" }],
      "focus": { "target": "auth" },
      "boards": {
        "cold": { "file": "pages/cold.html", "page": "flow", "x": 0, "y": 0, "w": 402, "h": 874, "title": "Cold start" },
        "locked": { "file": "pages/locked.html", "page": "flow", "x": 782, "y": -1400, "w": 402, "h": 874 },
        "auth": { "file": "pages/auth.html", "page": "flow", "x": 1840, "y": -1400, "w": 402, "h": 874 },
        "doc": { "file": "pages/doc.html", "page": "flow", "x": 2600, "y": 0, "w": 402, "h": 874 },
        "web": { "file": "pages/web.html", "page": "flow", "x": 1640, "y": 1200, "w": 402, "h": 874 },
        "comments": { "file": "pages/comments.html", "page": "flow", "x": 3482, "y": 0, "w": 402, "h": 874 },
        "promo": { "file": "pages/promo.html", "page": "flow", "x": 0, "y": 2400, "w": 1280, "h": 800 },
        "lone": { "file": "pages/lone.html", "page": "flow", "x": 0, "y": 4000, "w": 402, "h": 874 },
        "elsewhere": { "file": "pages/elsewhere.html", "page": "other", "x": 0, "y": 0, "w": 402, "h": 874 }
      },
      "notes": {
        "access": { "kind": "condition", "page": "flow", "x": 882, "y": 365, "text": "Readable?" },
        "kind": { "kind": "condition", "page": "flow", "x": 1740, "y": 365, "text": "What is it?" },
        "title": { "kind": "title", "page": "flow", "text": "Reader" }
      },
      "edges": {
        "open": { "from": "cold", "to": "access", "label": "Paste a link" },
        "readable": { "from": "access", "to": "kind", "label": "Readable" },
        "private": { "from": "access", "to": "locked", "label": "Private" },
        "borrow": { "from": "locked", "to": "auth", "label": "Use Safari" },
        "granted": { "from": "auth", "to": "kind", "label": "Continue" },
        "document": { "from": "kind", "to": "doc", "label": "document" },
        "page": { "from": "kind", "to": "web", "label": "html" },
        "comment": { "from": "doc", "to": "comments" },
        "back": { "from": "comments", "to": "doc", "label": "Close" },
        "teaser": { "from": "promo", "to": "doc", "label": "Read more" },
        "away": { "from": "cold", "to": "elsewhere", "label": "Other page" }
      }
    }
    """
    let value = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
    canvas = try #require(CanvasSpec(json: value))
  }

  @Test func decodesEdgesAndConditionPositions() throws {
    #expect(canvas.edges.count == 11)
    #expect(canvas.edges["open"] == EdgeSpec(from: "cold", to: "access", label: "Paste a link"))
    #expect(canvas.edges["comment"]?.label == nil)
    #expect(canvas.notes["access"]?.x == 882)
  }

  @Test func onlyPagesWithEdgesHaveAFlow() {
    #expect(ArtboardFlow(canvas: canvas, page: "flow").hasFlow)
    #expect(!ArtboardFlow(canvas: canvas, page: "other").hasFlow)
  }

  @Test func startsAreBoardsWithoutIncomingEdgesTopThenLeft() {
    let flow = ArtboardFlow(canvas: canvas, page: "flow")
    #expect(flow.starts == ["cold", "promo"])
    #expect(flow.start(focus: nil) == "cold")
    #expect(flow.start(focus: "auth") == "auth")
    #expect(flow.start(focus: "lone") == "cold")
  }

  @Test func aCycleWithoutAnyStartBeginsAtTheFirstFlowBoard() throws {
    let json = """
    { "version": 1, "pages": [{ "id": "p" }],
      "boards": {
        "a": { "file": "a.html", "page": "p", "x": 500, "y": 0, "w": 10, "h": 10 },
        "b": { "file": "b.html", "page": "p", "x": 0, "y": 0, "w": 10, "h": 10 }
      },
      "edges": { "ab": { "from": "a", "to": "b" }, "ba": { "from": "b", "to": "a" } } }
    """
    let looped = try #require(CanvasSpec(json: try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))))
    let flow = ArtboardFlow(canvas: looped, page: "p")
    #expect(flow.starts.isEmpty)
    #expect(flow.start(focus: nil) == "b")
  }

  @Test func exitsStayOnThePageAndFollowTargetPosition() {
    let flow = ArtboardFlow(canvas: canvas, page: "flow")
    #expect(flow.exits(from: "cold").map(\.edge) == ["open"])
    #expect(flow.exits(from: "cold").first?.isCondition == true)
    #expect(flow.exits(from: "access").map(\.edge) == ["private", "readable"])
    #expect(flow.exits(from: "comments").map(\.target) == ["doc"])
    #expect(flow.exits(from: "web").isEmpty)
  }

  @Test func aBranchCarriesTheConditionAndItsExits() throws {
    let flow = ArtboardFlow(canvas: canvas, page: "flow")
    let branch = try #require(flow.branch("access"))
    #expect(branch.text == "Readable?")
    #expect(branch.exits.map(\.label) == ["Private", "Readable"])
    #expect(branch.exits.map(\.isCondition) == [false, true])
    #expect(flow.branch("cold") == nil)
  }

  @Test func hotspotsMayTakeTheBoardsEdgesAndTheBranchesTheyLeadTo() {
    let flow = ArtboardFlow(canvas: canvas, page: "flow")
    #expect(flow.hotspotEdges(for: "cold") == ["open", "readable", "private", "document", "page"])
    #expect(flow.hotspotEdges(for: "doc") == ["comment"])
    #expect(flow.hotspotEdges(for: "lone").isEmpty)
    #expect(flow.target(of: "private") == "locked")
    #expect(flow.target(of: "away") == nil)
    #expect(flow.exit("private") == FlowExit(edge: "private", label: "Private", target: "locked", isCondition: false))
    #expect(flow.exit("open")?.isCondition == true)
    #expect(flow.exit("away") == nil)
  }

  @Test func theOutlineIndentsBranchesAndPointsBackAtWhatItAlreadyShowed() {
    let flow = ArtboardFlow(canvas: canvas, page: "flow")
    let rows = flow.outline(from: "cold")
    let expected: [FlowOutlineRow] = [
      .init(kind: .board("cold"), depth: 0),
      .init(kind: .edge("Paste a link"), depth: 0),
      .init(kind: .condition("access"), depth: 0),
      .init(kind: .branch("Private"), depth: 1),
      .init(kind: .board("locked"), depth: 1),
      .init(kind: .edge("Use Safari"), depth: 1),
      .init(kind: .board("auth"), depth: 1),
      .init(kind: .edge("Continue"), depth: 1),
      .init(kind: .condition("kind"), depth: 1),
      .init(kind: .branch("document"), depth: 2),
      .init(kind: .board("doc"), depth: 2),
      .init(kind: .board("comments"), depth: 2),
      .init(kind: .edge("Close"), depth: 2),
      .init(kind: .revisit("doc"), depth: 2),
      .init(kind: .branch("html"), depth: 2),
      .init(kind: .board("web"), depth: 2),
      .init(kind: .branch("Readable"), depth: 1),
      .init(kind: .revisit("kind"), depth: 1),
    ]
    #expect(rows == expected)
  }

  @Test func aWalkGoesForwardBackAndRemembersWhereItHasBeen() {
    var walk = FlowWalk(start: "cold")
    #expect(walk.step == 1)
    let stuck = walk.back()
    #expect(!stuck)
    walk.go(to: "locked")
    walk.go(to: "auth")
    #expect(walk.step == 3)
    #expect(walk.visited == ["cold", "locked", "auth"])
    let moved = walk.back()
    #expect(moved)
    #expect(walk.current == "locked")
    #expect(walk.visited.contains("auth"))
    walk.restart(at: "promo")
    #expect(walk.current == "promo")
    #expect(walk.step == 1)
    #expect(walk.visited == ["promo"])
  }
}
