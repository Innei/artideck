@testable import ArtideckKit
import Foundation
import Testing

struct DocumentPagesTests {
  private func payload(page: String?, missing: Bool = false, title: String? = "评论投递") -> JSONValue {
    var pages: [String: JSONValue] = [
      "home": "index",
      "order": ["index", "batch", "brief", "dup-pi", "extra"],
      "states": ["batch": "aa", "brief": "bb", "dup-pi": "cc", "extra": "dd"],
      "tree": [
        ["page": "index", "title": "评论送达管线"],
        ["group": "设计", "children": [
          ["page": "batch", "title": "批量评论"],
          ["group": "输出", "children": [["page": "brief", "title": "Brief 输出契约"]]],
        ]],
        ["group": "排查", "children": [["page": "dup-pi", "title": ""]]],
      ],
    ]
    if let title { pages["title"] = .string(title) }
    var body: [String: JSONValue] = ["state": ["root": ["type": "root"]], "pages": .object(pages)]
    if let page { body["page"] = .string(page) }
    if missing { body["pageMissing"] = true }
    return .object(body)
  }

  @Test func aSinglePageDocumentHasNoPages() {
    #expect(DocumentPages(payload: ["state": ["root": ["type": "root"]]]) == nil)
    #expect(DocumentPages(payload: nil) == nil)
  }

  @Test func readsTheTreeInReadingOrderWithEachPagesGroups() throws {
    let pages = try #require(DocumentPages(payload: payload(page: "brief")))
    #expect(pages.title == "评论投递")
    #expect(pages.current == "brief")
    #expect(pages.entries.map(\.page) == ["index", "batch", "brief", "dup-pi", "extra"])
    #expect(pages.entries.map(\.groups) == [[], ["设计"], ["设计", "输出"], ["排查"], []])
    #expect(pages.entries.map(\.title) == ["评论送达管线", "批量评论", "Brief 输出契约", "dup-pi", "extra"])
  }

  @Test func neighboursFollowTheReadingOrder() throws {
    let middle = try #require(DocumentPages(payload: payload(page: "brief")))
    #expect(middle.previous?.page == "batch")
    #expect(middle.next?.page == "dup-pi")
    let first = try #require(DocumentPages(payload: payload(page: nil)))
    #expect(first.current == "index")
    #expect(first.previous == nil)
    #expect(first.next?.page == "batch")
    let last = try #require(DocumentPages(payload: payload(page: "extra")))
    #expect(last.next == nil)
  }

  @Test func aPageThatIsGoneShowsTheHomePage() throws {
    let pages = try #require(DocumentPages(payload: payload(page: "index", missing: true)))
    #expect(pages.current == "index")
    #expect(pages.missing)
  }

  @Test func sectionsFollowTheGroupsAsTheyAppear() throws {
    let pages = try #require(DocumentPages(payload: payload(page: "brief")))
    #expect(pages.sections.map(\.groups) == [[], ["设计"], ["设计", "输出"], ["排查"], []])
    #expect(pages.sections.map { $0.entries.map(\.page) } == [["index"], ["batch"], ["brief"], ["dup-pi"], ["extra"]])
  }

  @Test func aDocumentWithoutAStoredNameIsNamedByItsHomePage() throws {
    let pages = try #require(DocumentPages(payload: payload(page: "brief", title: nil)))
    #expect(pages.title == "评论送达管线")
  }

  @Test(arguments: [
    ("2.3.15", true), ("2.3.16", true), ("2.4.0", true), ("10.0.0", true),
    ("2.3.14", false), ("2.3.15-beta.1", false), ("local-ff84140bae42", false), ("", false),
  ])
  func aHubKnowsPagesFromItsVersion(version: String, knows: Bool) {
    #expect(DocumentPages.hubKnowsPages(version) == knows)
  }

  @Test func onlyAnotherPageFromAnOnlineOldHubIsShownAsPublished() {
    #expect(DocumentPages.needsNewerHub(page: "brief", online: true, hubVersion: "2.3.14"))
    #expect(DocumentPages.needsNewerHub(page: "brief", online: true, hubVersion: nil))
    #expect(!DocumentPages.needsNewerHub(page: "brief", online: true, hubVersion: "2.3.15"))
    #expect(!DocumentPages.needsNewerHub(page: "brief", online: false, hubVersion: "2.3.14"))
    #expect(!DocumentPages.needsNewerHub(page: nil, online: true, hubVersion: "2.3.14"))
    #expect(!DocumentPages.needsNewerHub(page: "index", online: true, hubVersion: "2.3.14"))
  }

  @Test func anEventWithoutAPageIsTheHomePages() {
    #expect(DocumentPages.isFor(event: ["type": "doc-update"], page: nil))
    #expect(!DocumentPages.isFor(event: ["type": "doc-update", "page": "brief"], page: nil))
    #expect(!DocumentPages.isFor(event: ["type": "doc-update"], page: "brief"))
    #expect(DocumentPages.isFor(event: ["type": "doc-update", "page": "brief"], page: "brief"))
    #expect(DocumentPages.isFor(event: ["type": "doc-update"], page: "index"))
  }

  @Test func aRelayRequestNamesItsPageButNotTheHomePage() {
    #expect(DocumentPages.relayRequest(["op": "state"], page: "brief") == ["op": "state", "page": "brief"])
    #expect(DocumentPages.relayRequest(["op": "state"], page: "index") == ["op": "state"])
    #expect(DocumentPages.relayRequest(["op": "state"], page: nil) == ["op": "state"])
  }
}
