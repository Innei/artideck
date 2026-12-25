import Foundation

/// The pages of a published document with pages, as Cloud sends them beside the page it shows: the
/// tree with each page's title, the reading order, and which page this is. A single-page document has none.
public struct DocumentPages: Equatable, Sendable {
  public static let home = "index"

  public struct Entry: Equatable, Sendable {
    public let page: String
    public let title: String
    /// The groups above the page, outermost first; empty at the top of the tree.
    public let groups: [String]
  }

  /// Pages next to each other under the same groups, as a menu shows them.
  public struct Section: Equatable, Sendable {
    public let groups: [String]
    public let entries: [Entry]
  }

  public let title: String
  public let homePage: String
  public let current: String
  /// The page asked for is gone, so this is the home page.
  public let missing: Bool
  public let entries: [Entry]

  public init?(payload: JSONValue?) {
    guard let pages = payload?["pages"], pages.object != nil,
      let order = pages["order"]?.array?.compactMap(\.string), !order.isEmpty
    else { return nil }
    var titles: [String: String] = [:]
    var groups: [String: [String]] = [:]
    func walk(_ nodes: [JSONValue], _ above: [String]) {
      for node in nodes {
        if let group = node["group"]?.string {
          walk(node["children"]?.array ?? [], above + [group])
        } else if let page = node["page"]?.string, groups[page] == nil {
          groups[page] = above
          titles[page] = node["title"]?.string
        }
      }
    }
    walk(pages["tree"]?.array ?? [], [])
    entries = order.map { page in
      Entry(page: page, title: titles[page].flatMap { $0.isEmpty ? nil : $0 } ?? page, groups: groups[page] ?? [])
    }
    let home = pages["home"]?.string.flatMap { order.contains($0) ? $0 : nil } ?? order[0]
    homePage = home
    current = payload?["page"]?.string.flatMap { order.contains($0) ? $0 : nil } ?? home
    missing = payload?["pageMissing"]?.bool == true
    title = pages["title"]?.string.flatMap { $0.isEmpty ? nil : $0 } ?? entries.first { $0.page == home }?.title ?? home
  }

  private var index: Int? { entries.firstIndex { $0.page == current } }
  public var currentEntry: Entry? { index.map { entries[$0] } }
  public var previous: Entry? { index.flatMap { $0 > 0 ? entries[$0 - 1] : nil } }
  public var next: Entry? { index.flatMap { $0 + 1 < entries.count ? entries[$0 + 1] : nil } }

  public var sections: [Section] {
    var sections: [Section] = []
    for entry in entries {
      if let last = sections.last, last.groups == entry.groups {
        sections[sections.count - 1] = Section(groups: last.groups, entries: last.entries + [entry])
      } else {
        sections.append(Section(groups: entry.groups, entries: [entry]))
      }
    }
    return sections
  }

  // MARK: Rules shared with the web viewer (packages/shared/src/document-pages.ts)

  private static let reserved: Set<String> = ["view", "preview", "block", "embed", "pages", "meta"]

  /// A page id as an address can carry it: lowercase letters, digits and hyphens, not a reserved word.
  public static func isPageId(_ page: String) -> Bool {
    guard (1...64).contains(page.count), !reserved.contains(page) else { return false }
    return page.enumerated().allSatisfy { offset, char in
      char.isASCII && (char.isLowercase || char.isNumber || (offset > 0 && char == "-"))
    }
  }

  private static let firstVersion = (2, 3, 15)

  /// Whether a hub of this version reads and writes pages; one that does not say, or a local build, is taken to be older.
  public static func hubKnowsPages(_ version: String?) -> Bool {
    guard let version, let match = version.wholeMatch(of: /(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?/),
      let major = Int(match.1), let minor = Int(match.2), let patch = Int(match.3)
    else { return false }
    let core = (major, minor, patch)
    if core == firstVersion { return match.4 == nil }
    return core > firstVersion
  }

  /// Another page live from a hub too old to know pages: it would answer with the home page and take
  /// edits into it, so the page is shown as published instead.
  public static func needsNewerHub(page: String?, online: Bool, hubVersion: String?) -> Bool {
    guard let page, page != home, online else { return false }
    return !hubKnowsPages(hubVersion)
  }

  /// Whether a document event is about `page`: events without a page are the home page's.
  public static func isFor(event: JSONValue, page: String?) -> Bool {
    (event["page"]?.string ?? home) == (page ?? home)
  }

  /// A relayed document request for `page`; the home page is left unnamed.
  public static func relayRequest(_ body: JSONValue, page: String?) -> JSONValue {
    guard let page, page != home, var object = body.object else { return body }
    object["page"] = .string(page)
    return .object(object)
  }
}
