import Foundation

/// The app's own scheme for the document page: `artideck-doc://host/…` serves the built viewer from the
/// app bundle, `artideck-doc://asset/<host>/<path>` an image under the document's content base.
public enum DocumentAsset {
  public static let scheme = "artideck-doc"
  public static let page = URL(string: "\(scheme)://host/app-host.html")!

  /// Whether a script message comes from the document page itself: its main frame on the app's own
  /// scheme. Frames inside it (a dynamic block's sandboxed iframe) never reach the bridge.
  public static func isPageFrame(scheme: String, host: String, isMainFrame: Bool) -> Bool {
    isMainFrame && scheme == Self.scheme && host == "host"
  }

  /// The content base on the app scheme, so the page's images come through the app and its disk cache.
  public static func hostBase(for contentBase: URL) -> URL? {
    guard contentBase.scheme == "https", let host = contentBase.host() else { return nil }
    var path = contentBase.path(percentEncoded: true)
    if !path.hasSuffix("/") { path += "/" }
    return URL(string: "\(scheme)://asset/\(host)\(path)")
  }

  /// The https address an asset URL stands for, when it is on one of the hosts the app named.
  public static func remote(for url: URL, allowedHosts: Set<String>) -> URL? {
    guard url.scheme == scheme, url.host() == "asset" else { return nil }
    let path = url.path(percentEncoded: true)
    let parts = path.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
    guard let host = parts.first.map(String.init), allowedHosts.contains(host), parts.count == 2 else { return nil }
    var text = "https://\(host)/\(parts[1])"
    if let query = url.query(percentEncoded: true) { text += "?\(query)" }
    return URL(string: text)
  }

  /// The file under the bundled viewer folder a page URL names; nil for anything outside it.
  public static func bundlePath(for url: URL) -> String? {
    guard url.scheme == scheme, url.host() == "host" else { return nil }
    let path = url.path(percentEncoded: false).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    guard !path.isEmpty, !path.split(separator: "/").contains(where: { $0 == ".." || $0 == "." }) else { return nil }
    return path
  }

  public static func mimeType(for path: String) -> String {
    switch (path as NSString).pathExtension.lowercased() {
    case "html": "text/html; charset=utf-8"
    case "js", "mjs": "text/javascript"
    case "css": "text/css"
    case "json": "application/json"
    case "wasm": "application/wasm"
    case "svg": "image/svg+xml"
    case "png": "image/png"
    case "jpg", "jpeg": "image/jpeg"
    case "gif": "image/gif"
    case "webp": "image/webp"
    case "woff2": "font/woff2"
    case "woff": "font/woff"
    case "ttf": "font/ttf"
    case "otf": "font/otf"
    case "txt": "text/plain; charset=utf-8"
    default: "application/octet-stream"
    }
  }
}
