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

    let body = app.textViews.firstMatch
    body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 150)).tap()
    XCTAssertTrue(app.buttons["Bold"].waitForExistence(timeout: 10), "tapping the body opens the format pill")
    app.typeText("\(marker)app")
    shot("2-editing")

    waitFor(body, valueContains: "\(marker)agent", timeout: 120)
    shot("3-agent-edit")

    app.buttons["Hide keyboard"].tap()
    body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 300)).doubleTap()
    let comment = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Comment' AND (elementType == %d OR elementType == %d)", XCUIElement.ElementType.menuItem.rawValue, XCUIElement.ElementType.button.rawValue)).firstMatch
    if !comment.waitForExistence(timeout: 3), app.buttons["Next Page"].exists { app.buttons["Next Page"].tap() }
    XCTAssertTrue(comment.waitForExistence(timeout: 10), "the selection menu offers Comment")
    shot("4-selection-menu")
    comment.tap()
    let send = app.buttons["Send"]
    XCTAssertTrue(send.waitForExistence(timeout: 10), "the composer opens")
    app.typeText("\(marker)comment")
    send.tap()
    XCTAssertTrue(text(containing: "\(marker)comment").waitForExistence(timeout: 30), "the sent comment shows in the sheet")
    shot("5-comment")

    XCTAssertTrue(text(containing: "\(marker)reply").waitForExistence(timeout: 120), "the agent reply arrives in the sheet")
    shot("6-agent-reply")

    let close = app.navigationBars.buttons.matching(NSPredicate(format: "label ==[c] 'close'")).firstMatch
    XCTAssertTrue(close.waitForExistence(timeout: 5), "the comments sheet has a close button")
    close.tap()
    let locked = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Edit on a computer'")).firstMatch
    for _ in 0..<12 where !(locked.exists && locked.isHittable) { body.swipeUp() }
    XCTAssertTrue(locked.exists, "a complex block shows the lock while editing")
    shot("7-locked")

    waitFor(capsule, labelPrefix: "Offline", timeout: 120)
    XCTAssertFalse(locked.exists, "the lock goes away once editing stops")
    shot("8-offline")
  }

  private func text(containing value: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", value, value)).firstMatch
  }

  private func waitFor(_ element: XCUIElement, labelPrefix: String, timeout: TimeInterval) {
    let found = expectation(for: NSPredicate(format: "label BEGINSWITH %@", labelPrefix), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func waitFor(_ element: XCUIElement, valueContains value: String, timeout: TimeInterval) {
    let found = expectation(for: NSPredicate(format: "value CONTAINS %@", value), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
