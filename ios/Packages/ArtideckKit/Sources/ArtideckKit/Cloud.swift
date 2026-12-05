import Foundation

public enum Cloud {
  public static let origin: URL = {
    #if DEBUG
    if let override = ProcessInfo.processInfo.environment["ARTIDECK_ORIGIN"].flatMap(URL.init(string:)) { return override }
    #endif
    return URL(string: "https://artideck.dev")!
  }()

  public static let host = origin.host() ?? "artideck.dev"
}
