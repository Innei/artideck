public enum DocumentFormat {
  public static let version = 1
  static let formatOneMinor = "1.126"

  public enum Editing: Equatable, Sendable {
    case allowed
    case updateApp
    case updateComputer
  }

  public static func editing(hostFormat: Int?, hostVersion: String?) -> Editing {
    if hostVersion?.hasPrefix("local-") == true { return .allowed }
    guard let hostFormat else {
      return minor(of: hostVersion) == formatOneMinor ? .allowed : .updateComputer
    }
    if hostFormat == version { return .allowed }
    return hostFormat > version ? .updateApp : .updateComputer
  }

  private static func minor(of version: String?) -> String? {
    let parts = (version ?? "").split(separator: ".")
    guard parts.count >= 3 else { return nil }
    return "\(parts[0]).\(parts[1])"
  }
}
