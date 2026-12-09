import ArtideckKit
import Foundation

public enum DocumentCatalog {
  public static var contentBase: URL? {
    Bundle.module.url(forResource: "Catalog", withExtension: nil).map { URL(fileURLWithPath: $0.path, isDirectory: true) }
  }

  public static func state() throws -> JSONValue {
    guard let url = contentBase?.appending(path: "node-catalog.json") else { throw CocoaError(.fileNoSuchFile) }
    return try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
  }
}
