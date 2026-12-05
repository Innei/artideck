import CryptoKit
import Foundation

public struct PKCE: Sendable, Equatable {
  public let verifier: String

  public init(verifier: String) {
    self.verifier = verifier
  }

  public static func make() -> PKCE {
    PKCE(verifier: randomURLSafe(bytes: 32))
  }

  public var challenge: String {
    base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
  }
}

func randomURLSafe(bytes count: Int) -> String {
  var generator = SystemRandomNumberGenerator()
  return base64URL(Data((0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }))
}

func base64URL(_ data: Data) -> String {
  data.base64EncodedString()
    .replacingOccurrences(of: "+", with: "-")
    .replacingOccurrences(of: "/", with: "_")
    .replacingOccurrences(of: "=", with: "")
}
