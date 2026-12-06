import Foundation

public struct Space: Sendable, Hashable, Decodable {
  public enum Kind: String, Sendable, Hashable, Decodable {
    case personal, team
  }

  public let id: String
  public let kind: Kind
  public let slug: String?
  public let name: String?
  public let plan: String

  public init(id: String, kind: Kind, slug: String?, name: String?, plan: String) {
    self.id = id
    self.kind = kind
    self.slug = slug
    self.name = name
    self.plan = plan
  }

  public var paid: Bool { ["pro", "max", "team"].contains(plan) }
}
