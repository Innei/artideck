import Foundation

public enum ArtifactType: Hashable, Sendable, Codable {
  case document, verify, html, slides, artboard, report, whiteboard, storyboard
  case other(String)

  public init(rawValue: String) {
    switch rawValue {
    case "document": self = .document
    case "verify": self = .verify
    case "html": self = .html
    case "slides": self = .slides
    case "artboard": self = .artboard
    case "report": self = .report
    case "whiteboard": self = .whiteboard
    case "storyboard": self = .storyboard
    default: self = .other(rawValue)
    }
  }

  public init(from decoder: Decoder) throws {
    self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }

  public var rawValue: String {
    switch self {
    case .document: "document"
    case .verify: "verify"
    case .html: "html"
    case .slides: "slides"
    case .artboard: "artboard"
    case .report: "report"
    case .whiteboard: "whiteboard"
    case .storyboard: "storyboard"
    case .other(let name): name
    }
  }
}

public struct Artifact: Sendable, Decodable {
  public let type: ArtifactType
  public let title: String?
  public let updatedAt: String
  public let visibility: String
  public let owner: Bool
  public let access: String
  public let published: Bool
  public let contentBase: URL?
  public let liveContentBase: URL?
  public let version: Int?
  public let payload: JSONValue?

  public var blockContentBase: URL? { contentBase ?? liveContentBase }
}
