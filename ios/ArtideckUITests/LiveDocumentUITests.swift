import XCTest

@MainActor
final class LiveDocumentUITests: XCTestCase {
  private let marker = ProcessInfo.processInfo.environment["E2E_MARKER"] ?? "e2e"
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testALiveDocumentEditsSyncsAndComments() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_ARTIFACT"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTIFACT pointing at a live hub")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))

    let capsule = app.buttons["live.capsule"]
    XCTAssertTrue(capsule.waitForExistence(timeout: 30), "a live document shows the live capsule")
    waitFor(capsule, labelPrefix: "Live", timeout: 60)
    shot("1-live")

    // The document is the web viewer built into the app; editing, the selection menu and the marks are the page's.
    let page = app.webViews.firstMatch
    XCTAssertTrue(page.waitForExistence(timeout: 30), "the document opens in the built-in viewer")
    page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
    app.typeText("\(marker)app")
    shot("2-editing")

    XCTAssertTrue(text(containing: "\(marker)agent").waitForExistence(timeout: 120), "the agent's edit arrives over the relay")
    shot("3-agent-edit")

    if app.buttons["Hide keyboard"].exists { app.buttons["Hide keyboard"].tap() }
    page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).doubleTap()
    let comment = page.buttons["Comment"]
    XCTAssertTrue(comment.waitForExistence(timeout: 10), "the page's selection menu offers Comment")
    shot("4-selection-menu")
    comment.tap()
    let send = app.buttons["Send"]
    XCTAssertTrue(send.waitForExistence(timeout: 10), "the native composer opens on the selection")
    app.typeText("\(marker)comment")
    send.tap()
    XCTAssertTrue(text(containing: "\(marker)comment").waitForExistence(timeout: 30), "the sent comment shows in the sheet")
    shot("5-comment")

    XCTAssertTrue(text(containing: "\(marker)reply").waitForExistence(timeout: 120), "the agent reply arrives in the sheet")
    shot("6-agent-reply")

    let close = app.navigationBars.buttons.matching(NSPredicate(format: "label ==[c] 'close'")).firstMatch
    XCTAssertTrue(close.waitForExistence(timeout: 5), "the comments sheet has a close button")
    close.tap()

    waitFor(capsule, labelPrefix: "Offline", timeout: 120)
    shot("7-offline")
  }

  private func text(containing value: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", value, value)).firstMatch
  }

  private func waitFor(_ element: XCUIElement, labelPrefix: String, timeout: TimeInterval) {
    let found = expectation(for: NSPredicate(format: "label BEGINSWITH %@", labelPrefix), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
