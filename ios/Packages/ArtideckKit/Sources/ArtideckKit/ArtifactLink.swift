import Foundation

public struct ArtifactLink: Hashable, Sendable {
  public let id: String
  public let key: String?

  public init(id: String, key: String? = nil) {
    self.id = id
    self.key = key
  }

  public init?(url: URL) {
    guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
    let segments: [String]
    switch parts.scheme?.lowercased() {
    case "https" where parts.host?.lowercased() == Cloud.host:
      segments = parts.path.split(separator: "/").map(String.init)
    case "artideck":
      segments = ([parts.host ?? ""] + parts.path.split(separator: "/").map(String.init))
    default:
      return nil
    }
    guard segments.count == 2, segments[0] == "a", Self.isAddress(segments[1]) else { return nil }
    let key = parts.queryItems?.first(where: { $0.name == "key" })?.value
    self.init(id: segments[1], key: key?.isEmpty == false ? key : nil)
  }

  public init?(text: String) {
    let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    let range = NSRange(text.startIndex..., in: text)
    let found = detector?.matches(in: text, range: range).compactMap { $0.url.flatMap(ArtifactLink.init(url:)) }
    if let first = found?.first {
      self = first
      return
    }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed), let link = ArtifactLink(url: url) else { return nil }
    self = link
  }

  public var webURL: URL {
    var parts = URLComponents(url: Cloud.origin, resolvingAgainstBaseURL: false)!
    parts.path = "/a/\(id)"
    if let key { parts.queryItems = [URLQueryItem(name: "key", value: key)] }
    return parts.url!
  }

  private static func isAddress(_ id: String) -> Bool {
    let word = id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    let hex = id.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    return (id.count == 21 && word) || (id.count == 32 && hex)
  }
}
