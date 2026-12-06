import ArtideckKit
import Foundation
import Testing

private func item(_ id: String, _ title: String?, project: String? = "innei/ryugi-cloud", at updatedAt: String, version: Int? = 1, waiting: Int = 0, type: ArtifactType = .document) -> LibraryItem {
  LibraryItem(id: id, url: URL(string: "https://artideck.dev/a/\(id)")!, type: type, title: title, project: project, updatedAt: updatedAt, version: version, waiting: waiting)
}

private let freePersonal = Space(id: "u1", kind: .personal, slug: nil, name: nil, plan: "free")
private let paidPersonal = Space(id: "u1", kind: .personal, slug: nil, name: nil, plan: "pro")
private let paidTeam = Space(id: "t1", kind: .team, slug: "acme", name: "Acme", plan: "team")

private let items = [
  item("doc-old", "Retry policy", at: "2026-12-01T10:00:00.000Z"),
  item("board-waiting", "Library shelves", at: "2026-12-06T08:00:00.000Z", waiting: 3, type: .artboard),
  item("verify-waiting", "Check on save", project: "innei/artideck", at: "2026-12-06T04:00:00.000Z", waiting: 1, type: .verify),
  item("doc-new", "iOS dashboard", at: "2026-12-06T09:00:00.000Z"),
  item("draft", "Unpublished draft", project: "innei/artideck", at: "2026-12-06T09:30:00.000Z", version: nil),
  item("loose", "Sync diagram", project: nil, at: "2026-12-04T00:00:00.000Z", type: .whiteboard),
]

struct LibraryLayoutTests {
  @Test func waitingItemsLeadAsAStripAndDoNotRepeatBelow() {
    let layout = LibraryLayout(items: items, space: freePersonal)
    #expect(layout.waiting.map(\.id) == ["board-waiting", "verify-waiting"])
    #expect(layout.recent.map(\.id) == ["doc-new", "loose", "doc-old"])
  }

  @Test func unpublishedItemsShowOnlyInAPaidPersonalSpace() {
    #expect(!LibraryLayout(items: items, space: freePersonal).recent.contains { $0.id == "draft" })
    #expect(!LibraryLayout(items: items, space: paidTeam).recent.contains { $0.id == "draft" })
    #expect(LibraryLayout(items: items, space: paidPersonal).recent.map(\.id) == ["draft", "doc-new", "loose", "doc-old"])
  }

  @Test func projectCountsCoverWhatIsShownNewestProjectFirstAndLooseLast() {
    #expect(LibraryLayout(items: items, space: paidPersonal).projects == [
      ProjectCount(project: .named("innei/artideck"), count: 2),
      ProjectCount(project: .named("innei/ryugi-cloud"), count: 3),
      ProjectCount(project: .unassigned, count: 1),
    ])
    #expect(LibraryLayout(items: items, space: freePersonal).projects == [
      ProjectCount(project: .named("innei/ryugi-cloud"), count: 3),
      ProjectCount(project: .named("innei/artideck"), count: 1),
      ProjectCount(project: .unassigned, count: 1),
    ])
  }

  @Test func aProjectFilterNarrowsTheStripAndTheList() {
    let layout = LibraryLayout(items: items, space: freePersonal, project: .named("innei/artideck"))
    #expect(layout.waiting.map(\.id) == ["verify-waiting"])
    #expect(layout.recent.isEmpty)
    #expect(LibraryLayout(items: items, space: freePersonal, project: .unassigned).recent.map(\.id) == ["loose"])
    #expect(LibraryLayout(items: items, space: freePersonal, project: .named("innei/artideck")).projects.count == 3)
  }

  @Test func searchMatchesTitlesIgnoringCaseAsOneFlatList() {
    let layout = LibraryLayout(items: items, space: freePersonal, query: "  LIBRARY ")
    #expect(layout.searching)
    #expect(layout.waiting.isEmpty)
    #expect(layout.recent.map(\.id) == ["board-waiting"])
    #expect(layout.link == nil)
    #expect(LibraryLayout(items: items, space: freePersonal, query: "i").recent.map(\.id) == ["doc-new", "board-waiting", "loose", "doc-old"])
    #expect(LibraryLayout(items: items, space: freePersonal, query: "nothing like this").recent.isEmpty)
  }

  @Test func searchStaysInsideTheProjectFilter() {
    let layout = LibraryLayout(items: items, space: freePersonal, project: .named("innei/artideck"), query: "check")
    #expect(layout.recent.map(\.id) == ["verify-waiting"])
    #expect(LibraryLayout(items: items, space: freePersonal, project: .named("innei/artideck"), query: "library").recent.isEmpty)
  }

  @Test func aBlankQueryIsNotASearch() {
    #expect(LibraryLayout(items: items, space: freePersonal, query: "   ").searching == false)
  }

  @Test(arguments: [
    ("https://artideck.dev/a/0uy4BS7RShR94jJjyFc2g", ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g")),
    ("look at https://artideck.dev/a/0uy4BS7RShR94jJjyFc2g?key=k9 please", ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g", key: "k9")),
    ("artideck.dev/a/0uy4BS7RShR94jJjyFc2g", ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g")),
    ("artideck://a/0uy4BS7RShR94jJjyFc2g", ArtifactLink(id: "0uy4BS7RShR94jJjyFc2g")),
  ])
  func aPastedLinkIsOfferedInsteadOfResults(text: String, link: ArtifactLink) {
    let layout = LibraryLayout(items: items, space: freePersonal, query: text)
    #expect(layout.link == link)
    #expect(layout.recent.isEmpty)
    #expect(layout.waiting.isEmpty)
  }

  @Test(arguments: ["a/b testing", "https://example.com/a/0uy4BS7RShR94jJjyFc2g", "artideck.dev/a/short"])
  func ordinaryTextIsNotALink(text: String) {
    #expect(LibraryLayout(items: items, space: freePersonal, query: text).link == nil)
  }

  @Test func anUntitledItemIsNamedByItsTypeAndId() {
    let untitled = item("0uy4BS7RShR94jJjyFc2g", nil, at: "2026-12-06T00:00:00.000Z")
    let blank = item("rrrTXBgtSIz3NwKG5aAPT", "  ", at: "2026-12-06T00:00:00.000Z")
    #expect(untitled.displayTitle(typeName: "Document") == "Document 0uy4BS")
    #expect(blank.displayTitle(typeName: "Board") == "Board rrrTXB")
    #expect(items[0].displayTitle(typeName: "Document") == "Retry policy")
  }
}
