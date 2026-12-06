import ArtideckKit
import Testing

extension Result {
  fileprivate var failure: Failure? {
    if case .failure(let error) = self { return error }
    return nil
  }
}

struct OpeningRouterTests {
  @Test func aReadableArtifactOpens() {
    #expect(OpeningRouter.step(after: .success(.document), signedIn: false, afterSignIn: false) == .open)
  }

  @Test(arguments: [CloudError.notFound, .signInRequired, .forbidden])
  func signedOutAndRefusedAsksToSignIn(error: CloudError) {
    #expect(OpeningRouter.step(after: .failure(error), signedIn: false, afterSignIn: false) == .signIn)
  }

  @Test func aRevokedTokenAsksToSignInAgain() {
    #expect(OpeningRouter.step(after: .failure(.signInRequired), signedIn: true, afterSignIn: false) == .signIn)
  }

  @Test(arguments: [CloudError.notFound, .forbidden])
  func signedInAndStillRefusedOffersSafari(error: CloudError) {
    #expect(OpeningRouter.step(after: .failure(error), signedIn: true, afterSignIn: false) == .unavailable)
    #expect(OpeningRouter.step(after: .failure(error), signedIn: true, afterSignIn: true) == .unavailable)
  }

  @Test func aFreshSignInIsNotAskedForAgain() {
    #expect(OpeningRouter.step(after: .failure(.signInRequired), signedIn: true, afterSignIn: true) == .unavailable)
  }

  @Test func otherFailuresKeepTheirOwnPage() {
    #expect(OpeningRouter.step(after: .failure(.linkExpired), signedIn: false, afterSignIn: false) == .expired)
    #expect(OpeningRouter.step(after: .failure(.offline), signedIn: true, afterSignIn: false) == .offline)
    #expect(OpeningRouter.step(after: .failure(.unreadable), signedIn: true, afterSignIn: false) == .failed)
    #expect(OpeningRouter.step(after: .failure(.server(status: 500, code: nil)), signedIn: false, afterSignIn: false) == .failed)
  }

  @Test func aRevokedTokenThatOnlySeesNotFoundAsksToSignInAgain() async {
    let outcome = await OpeningRouter.load(
      { () async throws(CloudError) -> Artifact in throw .notFound },
      signedIn: true,
      stillSignedIn: { () async throws(CloudError) in throw .signInRequired }
    )
    #expect(outcome.failure == .signInRequired)
    #expect(OpeningRouter.step(after: outcome.map(\.type), signedIn: true, afterSignIn: false) == .signIn)
  }

  @Test(arguments: [CloudError.forbidden, .offline])
  func aLiveTokenKeepsTheRealRefusal(probe: CloudError) async {
    let outcome = await OpeningRouter.load(
      { () async throws(CloudError) -> Artifact in throw .notFound },
      signedIn: true,
      stillSignedIn: { () async throws(CloudError) in throw probe }
    )
    #expect(outcome.failure == .notFound)
  }

  @Test func signedOutNeverProbesTheAccount() async {
    let outcome = await OpeningRouter.load(
      { () async throws(CloudError) -> Artifact in throw .forbidden },
      signedIn: false,
      stillSignedIn: { () async throws(CloudError) in Issue.record("probed while signed out") }
    )
    #expect(outcome.failure == .forbidden)
  }

  @Test func eachTypeHasItsScreen() {
    #expect(OpeningRouter.screen(for: .document) == .document)
    #expect(OpeningRouter.screen(for: .verify) == .verify)
    #expect(OpeningRouter.screen(for: .artboard) == .artboard)
    for type in [ArtifactType.html, .slides, .report, .whiteboard, .storyboard] {
      #expect(OpeningRouter.screen(for: type) == .web)
    }
    #expect(OpeningRouter.screen(for: .other("hologram")) == .web)
  }

  @Test func anUnpublishedVerifyReportOpensInTheWebViewerThatFollowsTheHub() {
    #expect(OpeningRouter.screen(for: .verify, published: false) == .web)
    #expect(OpeningRouter.screen(for: .verify, published: true) == .verify)
    #expect(OpeningRouter.screen(for: .document, published: false) == .document)
    #expect(OpeningRouter.screen(for: .artboard, published: false) == .artboard)
  }
}
