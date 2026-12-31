import Foundation

public struct ArtifactLink: Hashable, Sendable {
  public static let targetKeys = ["block", "group", "board", "frame", "page", "slide"]

  public let id: String
  public let key: String?
  public let target: [String: String]
  /// The page of a document with pages (`/a/<id>/<page>`); nil for its home page and every other link.
  public let page: String?

  public init(id: String, key: String? = nil, target: [String: String] = [:], page: String? = nil) {
    self.id = id
    self.key = key
    self.target = target
    self.page = page == DocumentPages.home ? nil : page
  }

  public init?(url: URL, origin: URL = Cloud.origin) {
    guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
    let segments: [String]
    switch parts.scheme?.lowercased() {
    case origin.scheme?.lowercased() where parts.host?.lowercased() == origin.host()?.lowercased() && parts.port == origin.port:
      segments = parts.path.split(separator: "/").map(String.init)
    case "artideck":
      segments = ([parts.host ?? ""] + parts.path.split(separator: "/").map(String.init))
    default:
      return nil
    }
    guard (2...3).contains(segments.count), segments[0] == "a", Self.isAddress(segments[1]) else { return nil }
    let page = segments.count == 3 ? segments[2] : nil
    if let page, !DocumentPages.isPageId(page) { return nil }
    let items = parts.queryItems ?? []
    let key = items.first(where: { $0.name == "key" })?.value
    var target: [String: String] = [:]
    for item in items where Self.targetKeys.contains(item.name) {
      if let value = item.value, !value.isEmpty { target[item.name] = value }
    }
    self.init(id: segments[1], key: key?.isEmpty == false ? key : nil, target: target, page: page)
  }

  /// The same link on another page of its document; nil or `index` is the home page.
  public func onPage(_ page: String?) -> ArtifactLink {
    ArtifactLink(id: id, key: key, target: target, page: page)
  }

  /// What the cache keeps this link's copy under: each page of a document has its own.
  public var cacheKey: String { page.map { "\(id)/\($0)" } ?? id }

  public init?(text: String, origin: URL = Cloud.origin) {
    let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    let range = NSRange(text.startIndex..., in: text)
    let found = detector?.matches(in: text, range: range).compactMap { $0.url.flatMap { ArtifactLink(url: $0, origin: origin) } }
    if let first = found?.first {
      self = first
      return
    }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed), let link = ArtifactLink(url: url, origin: origin) else { return nil }
    self = link
  }

  /// The address in Safari, with the share key and what the link points at.
  public var webURL: URL {
    var parts = URLComponents(url: Cloud.origin, resolvingAgainstBaseURL: false)!
    parts.path = page.map { "/a/\(id)/\($0)" } ?? "/a/\(id)"
    parts.queryItems = query(targetItems)
    return parts.url!
  }

  /// The share key first, then the given items; nil when there are none.
  private func query(_ items: [URLQueryItem]) -> [URLQueryItem]? {
    let all = (key.map { [URLQueryItem(name: "key", value: $0)] } ?? []) + items
    return all.isEmpty ? nil : all
  }

  /// What the link points at (block, group, board, frame, page, slide), in a fixed order.
  private var targetItems: [URLQueryItem] {
    Self.targetKeys.compactMap { name in target[name].map { URLQueryItem(name: name, value: $0) } }
  }

  /// The bare viewer page (`/a/<id>/view`) the app frames for types it has no screen of its own for. It
  /// takes the page of a document with pages as `?page=`, as Cloud's own shell frames it, and what the
  /// link points at as the viewer reads it from its address.
  public var viewURL: URL {
    var parts = URLComponents(url: Cloud.origin.appending(path: "a/\(id)/view"), resolvingAgainstBaseURL: false)!
    let items = page.map { page in [URLQueryItem(name: "page", value: page)] + targetItems.filter { $0.name != "page" } } ?? targetItems
    parts.queryItems = query(items)
    return parts.url!
  }

  /// The app's own address for this link, as the share extension hands it over: page, key and target kept.
  public var appURL: URL {
    var parts = URLComponents()
    parts.scheme = "artideck"
    parts.host = "a"
    parts.path = page.map { "/\(id)/\($0)" } ?? "/\(id)"
    parts.queryItems = query(targetItems)
    return parts.url!
  }

  private static func isAddress(_ id: String) -> Bool {
    let word = id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    let hex = id.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    return (id.count == 21 && word) || (id.count == 32 && hex)
  }
}
