import ArtideckKit
import Foundation

public enum DocumentCatalog {
  public static var contentBase: URL? {
    Bundle.module.url(forResource: "Catalog", withExtension: nil).map { URL(fileURLWithPath: $0.path, isDirectory: true) }
  }

  public static let comments = [DocumentAnchor(blockId: "llUcLu5Z", quote: "粗体，斜体")]

  public static let refs: [String: RefInfo] = [
    "I4FUTUOW3A5MJPFEk1bHF": RefInfo(title: "iOS 阅读器", verify: nil),
    "uVvbUqZP9skZG4s2VjoTZ": RefInfo(title: "iOS e2e", verify: nil),
    "eiRs0awdv4jSMcj255IyU": RefInfo(title: "iOS 阅读器验收", verify: .pending),
    "JD6S1Wddck6uZ8mK6Zw6E": RefInfo(title: "Editing playground", verify: nil),
  ]

  public static func state() throws -> JSONValue {
    guard let url = contentBase?.appending(path: "node-catalog.json") else { throw CocoaError(.fileNoSuchFile) }
    return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
  }
}
