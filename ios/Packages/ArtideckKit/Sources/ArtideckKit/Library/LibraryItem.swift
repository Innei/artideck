import Foundation

public struct LibraryItem: Sendable, Hashable, Decodable {
  public let id: String
  public let url: URL
  public let type: ArtifactType
  public let title: String?
  public let project: String?
  public let updatedAt: String
  public let version: Int?
  public let waiting: Int

  public init(id: String, url: URL, type: ArtifactType, title: String?, project: String?, updatedAt: String, version: Int?, waiting: Int) {
    self.id = id
    self.url = url
    self.type = type
    self.title = title
    self.project = project
    self.updatedAt = updatedAt
    self.version = version
    self.waiting = waiting
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    url = try container.decode(URL.self, forKey: .url)
    type = try container.decode(ArtifactType.self, forKey: .type)
    title = try container.decodeIfPresent(String.self, forKey: .title)
    project = try container.decodeIfPresent(String.self, forKey: .project)
    updatedAt = try container.decode(String.self, forKey: .updatedAt)
    version = try container.decodeIfPresent(Int.self, forKey: .version)
    waiting = try container.decodeIfPresent(Int.self, forKey: .waiting) ?? 0
  }

  public var published: Bool { version != nil }
  public var link: ArtifactLink? {
    let key = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "key" }?.value
    return ArtifactLink(id: id, key: key?.isEmpty == false ? key : nil)
  }

  private enum CodingKeys: String, CodingKey {
    case id, url, type, title, project, updatedAt, version, waiting
  }
}
