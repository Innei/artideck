import CryptoKit
import Foundation

/// Images under a document's content base, kept on disk by their address without the grant segment,
/// so a document opened later, or offline, still finds them.
public final class ImageStore: Sendable {
  public static let shared = ImageStore(
    folder: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appending(path: "artideck/images")
  )

  private let folder: URL?
  private let transport: HTTPTransport

  public init(folder: URL?, transport: HTTPTransport = URLSession.shared) {
    self.folder = folder
    self.transport = transport
  }

  public func data(for url: URL) async -> Data? {
    let file = ContentAddress.stableKey(for: url).flatMap { key in
      folder?.appending(path: SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined())
    }
    if let file, let saved = try? Data(contentsOf: file) { return saved }
    guard let (data, response) = try? await transport.send(URLRequest(url: url)), (200..<300).contains(response.statusCode) else {
      return nil
    }
    if let file {
      try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? data.write(to: file, options: .atomic)
    }
    return data
  }
}
