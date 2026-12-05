import Foundation

public enum BoardSource {
  static let propsLimit = 4096

  public static func address(contentBase: String, board: BoardSpec, version: Double, runtimeVersion: String?) -> String {
    var address = "\(contentBase)\(board.file)?v=\(number(version))"
    if let runtimeVersion { address += "&rv=\(component(runtimeVersion))" }
    if let props = props(board) { address += "#ryugi-props=\(component(props))" }
    return address
  }

  public static func url(contentBase: String, board: BoardSpec, version: Double, runtimeVersion: String?) -> URL? {
    URL(string: address(contentBase: contentBase, board: board, version: version, runtimeVersion: runtimeVersion), encodingInvalidCharacters: true)
  }

  static func props(_ board: BoardSpec) -> String? {
    guard !board.isMedia, case .object(let object)? = board.props, !object.isEmpty else { return nil }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    guard let data = try? encoder.encode(JSONValue.object(object)), let json = String(data: data, encoding: .utf8), json.utf16.count <= propsLimit else { return nil }
    return json
  }

  static func number(_ value: Double) -> String {
    if value.rounded() == value, abs(value) < 1e21 { return String(Int64(value)) }
    return "\(value)"
  }

  private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")

  static func component(_ value: String) -> String {
    value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
  }
}
