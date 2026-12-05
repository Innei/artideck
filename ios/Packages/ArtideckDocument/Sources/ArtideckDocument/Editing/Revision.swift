import Foundation

public struct RevisionAuthor: Equatable, Sendable {
  public var name: String
  public var model: String?
  public var avatar: String?

  public init(name: String, model: String? = nil, avatar: String? = nil) {
    self.name = name
    self.model = model
    self.avatar = avatar
  }
}

public enum Revision {
  public static let human = "human"

  public static func message(_ message: String, author: RevisionAuthor?) -> String {
    guard let author, !author.name.isEmpty else { return message }
    var fields = [("author", author.name)]
    if let model = author.model, !model.isEmpty { fields.append(("model", model)) }
    if let avatar = author.avatar, !avatar.isEmpty { fields.append(("avatar", avatar)) }
    let body = fields.map { "\(quoted($0.0)):\(quoted($0.1))" }.joined(separator: ",")
    return "\(message)\n{\(body)}"
  }

  private static func quoted(_ text: String) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    return (try? encoder.encode(text)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
  }
}
