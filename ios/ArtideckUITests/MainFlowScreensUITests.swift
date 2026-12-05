import XCTest

@MainActor
final class MainFlowScreensUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testTheMainFlowScreensSignedOut() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let document = env["E2E_PUBLIC_DOCUMENT"], let web = env["E2E_PUBLIC_HTML"], let secret = env["E2E_ARTIFACT"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_PUBLIC_DOCUMENT, E2E_PUBLIC_HTML and E2E_ARTIFACT")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin]
    app.launch()
    XCTAssertTrue(app.staticTexts["Open from a link"].waitForExistence(timeout: 15), "a cold launch asks for a link")
    shot("s1-cold")

    app.open(try XCTUnwrap(URL(string: "artideck://a/\(document)")))
    XCTAssertTrue(app.buttons["Comments"].waitForExistence(timeout: 30), "a published document opens with its toolbar")
    XCTAssertFalse(app.buttons["live.capsule"].exists, "a signed-out reader gets no live capsule")
    sleep(2)
    shot("s2-doc-published")

    app.open(try XCTUnwrap(URL(string: "artideck://a/\(web)")))
    XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30), "an html artifact opens in a web content area")
    sleep(4)
    XCTAssertEqual(app.state, .runningForeground, "the web content stays in the app")
    shot("s3-web-type")

    app.open(try XCTUnwrap(URL(string: "artideck://a/\(secret)")))
    let signIn = app.buttons["Continue with Safari's sign-in"]
    XCTAssertTrue(signIn.waitForExistence(timeout: 30), "a private link signed out asks to sign in")
    shot("s4-no-access")
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
