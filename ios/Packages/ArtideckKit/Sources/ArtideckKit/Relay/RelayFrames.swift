import Foundation

public struct RelayPresence: Equatable, Sendable {
  public enum Rejection: String, Sendable {
    case full, paused, subscription
  }

  public var online: Bool
  public var version: String?
  public var documentFormat: Int?
  public var daemon: Bool
  public var machine: String?
  public var rejected: Rejection?
  public var reason: String?

  public init(
    online: Bool,
    version: String? = nil,
    documentFormat: Int? = nil,
    daemon: Bool = false,
    machine: String? = nil,
    rejected: Rejection? = nil,
    reason: String? = nil
  ) {
    self.online = online
    self.version = version
    self.documentFormat = documentFormat
    self.daemon = daemon
    self.machine = machine
    self.rejected = rejected
    self.reason = reason
  }

  public static let offline = RelayPresence(online: false)

  static let subscriptionRequired = "subscription required"

  static func rejection(for reason: String) -> Rejection {
    if reason.range(of: "daily", options: .caseInsensitive) != nil { return .paused }
    return reason == subscriptionRequired ? .subscription : .full
  }
}

public enum RelayUpdate: Equatable, Sendable {
  case presence(RelayPresence)
  case reply(rid: Int, result: Result<JSONValue, RelayError>)
  case event(JSONValue)

  public static func decode(_ text: String) -> RelayUpdate? {
    guard let value = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) else { return nil }
    switch value["t"]?.string {
    case "presence":
      return .presence(RelayPresence(
        online: value["online"]?.bool ?? false,
        version: value["version"]?.string,
        documentFormat: value["documentFormat"]?.number.map { Int($0) },
        daemon: value["daemon"]?.bool ?? false,
        machine: value["machine"]?.string
      ))
    case "reply":
      guard let rid = value["rid"]?.number.map({ Int($0) }), let body = value["body"] else { return nil }
      if body["ok"]?.bool == true { return .reply(rid: rid, result: .success(body["data"] ?? .null)) }
      return .reply(rid: rid, result: .failure(.refused(body["error"]?.string ?? "")))
    case "error":
      guard let rid = value["rid"]?.number.map({ Int($0) }) else { return nil }
      return .reply(rid: rid, result: .failure(.refused(value["error"]?.string ?? "")))
    case "event":
      return .event(value["body"] ?? .null)
    default:
      return nil
    }
  }
}

public enum RelayError: Error, Equatable, Sendable {
  case offline
  case refused(String)
}

enum RelayFrame {
  static let ping = "ping"
  static let pong = "pong"

  static func request(rid: Int, body: JSONValue) -> String {
    let frame: JSONValue = ["t": "request", "rid": .number(Double(rid)), "body": body]
    return (try? frame.data()).flatMap { String(data: $0, encoding: .utf8) } ?? ""
  }
}
