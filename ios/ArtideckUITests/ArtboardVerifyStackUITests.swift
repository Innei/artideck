import XCTest

/// A verify group shows its boards on one page, top to bottom; one board opens alone and goes back.
/// Needs E2E_ORIGIN, E2E_TOKEN and E2E_VERIFY_ARTBOARD naming a published artboard whose verify group
/// `pinch` holds wheel-before, wheel-after, pinch-before and pinch-after.
@MainActor
final class ArtboardVerifyStackUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testAVerifyGroupIsOnePageAndABoardOpensAlone() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_VERIFY_ARTBOARD"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_VERIFY_ARTBOARD")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))

    let stack = app.descendants(matching: .any)["artboard.page.pinch"]
    XCTAssertTrue(stack.waitForExistence(timeout: 30), "the verify group opens as one page")
    for board in ["wheel-before", "wheel-after", "pinch-before", "pinch-after"] {
      XCTAssertTrue(app.buttons["artboard.verify.alone.\(board)"].exists, "\(board) is on that page")
    }
    XCTAssertTrue(app.buttons["artboard.verify.alone.wheel-after"].isHittable, "the second board shows under the first")
    shot("1-stacked")

    let last = app.buttons["artboard.verify.alone.pinch-after"]
    let scroller = app.scrollViews["artboard.verify.stack"]
    for _ in 0..<6 where !last.isHittable { scroller.swipeUp() }
    XCTAssertTrue(last.isHittable, "the page scrolls down to the last board")
    XCTAssertTrue(app.buttons["Pass"].exists, "the verdict bar stays for the group")
    shot("2-scrolled")

    last.tap()
    let alone = app.descendants(matching: .any)["artboard.page.pinch-after"]
    XCTAssertTrue(alone.waitForExistence(timeout: 10), "the board opens on a page of its own")
    let together = app.buttons["artboard.verify.together"]
    XCTAssertTrue(together.waitForExistence(timeout: 5), "and offers to put the group back")
    shot("3-alone")

    together.tap()
    XCTAssertTrue(stack.waitForExistence(timeout: 10), "the group is one page again")
    XCTAssertFalse(together.exists)
    shot("4-together")
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
