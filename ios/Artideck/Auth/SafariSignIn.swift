import ArtideckKit
import AuthenticationServices
import UIKit

enum SafariSignInError: Error {
  case cancelled
  case failed
}

@MainActor
final class SafariSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
  private let anchor: ASPresentationAnchor
  private var session: ASWebAuthenticationSession?

  init(anchor: ASPresentationAnchor) {
    self.anchor = anchor
  }

  func callback(for signIn: AppSignIn) async throws -> URL {
    try await withCheckedThrowingContinuation { continuation in
      let session = ASWebAuthenticationSession(
        url: signIn.authorizeURL,
        callback: .https(host: Cloud.host, path: AppSignIn.callbackPath)
      ) { url, error in
        if let url {
          continuation.resume(returning: url)
        } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
          continuation.resume(throwing: SafariSignInError.cancelled)
        } else {
          continuation.resume(throwing: SafariSignInError.failed)
        }
      }
      session.prefersEphemeralWebBrowserSession = false
      session.presentationContextProvider = self
      self.session = session
      if !session.start() {
        continuation.resume(throwing: SafariSignInError.failed)
      }
    }
  }

  nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    MainActor.assumeIsolated { anchor }
  }
}
