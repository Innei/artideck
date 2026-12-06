import XCTest

@MainActor
final class ArtboardFlowUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testAFlowIsWalkedLikeAPrototype() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_FLOW"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_FLOW from ios/scripts/seed-flow.ts published to a local Worker")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))

    XCTAssertTrue(app.otherElements["artboard.flow"].waitForExistence(timeout: 30), "a page with edges opens in the flow player")
    XCTAssertFalse(app.collectionViews["artboard.pager"].isHittable)
    XCTAssertTrue(board("cold").waitForExistence(timeout: 30))
    let open = app.webViews.buttons["Open link"]
    XCTAssertTrue(open.waitForExistence(timeout: 30))
    sleep(1)
    shot("1-start")

    open.tap()
    let privateRow = element("artboard.flow.branch.private")
    XCTAssertTrue(privateRow.waitForExistence(timeout: 10), "a hotspot into a condition opens the branch sheet")
    XCTAssertTrue(element("artboard.flow.branch.readable").exists)
    sleep(1)
    shot("2-branch")
    privateRow.tap()
    XCTAssertTrue(board("locked").waitForExistence(timeout: 10))

    XCTAssertTrue(app.webViews.staticTexts["This link is private"].waitForExistence(timeout: 30))
    sleep(1)
    board("locked").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap()
    XCTAssertTrue(board("auth").waitForExistence(timeout: 10), "a board without hotspots and one edge advances on a tap anywhere")

    let next = app.buttons["artboard.flow.next"]
    waitHittable(next)
    next.tap()
    XCTAssertTrue(board("doc").waitForExistence(timeout: 10), "the pill follows the only edge")

    XCTAssertTrue(app.webViews.buttons["Comments"].waitForExistence(timeout: 30))
    sleep(1)
    app.webViews.links["View source"].tap()
    let flashed = expectation(for: NSPredicate(format: "value == %@", "flashed"), evaluatedWith: board("doc"))
    wait(for: [flashed], timeout: 5)
    XCTAssertTrue(app.webViews.staticTexts["Retry policy"].exists, "a link on a board that is not interactive does not navigate it")
    shot("3-flash")

    waitHittable(next)
    next.tap()
    XCTAssertTrue(board("desktop").waitForExistence(timeout: 10), "the pill takes the edge without a hotspot")
    XCTAssertTrue(app.buttons["artboard.flow.end"].waitForExistence(timeout: 10))
    XCUIDevice.shared.orientation = .landscapeLeft
    addTeardownBlock { XCUIDevice.shared.orientation = .portrait }
    sleep(3)
    XCTAssertTrue(board("desktop").exists, "rotating keeps the step")
    let window = app.windows.firstMatch.frame
    let shown = board("desktop").frame
    XCTAssertGreaterThan(window.width, window.height)
    XCTAssertEqual(shown.height, window.height, accuracy: 2, "a desktop board fills the height in landscape")
    XCTAssertLessThan(shown.width, window.width)
    shot("4-landscape", screen: true)
    XCUIDevice.shared.orientation = .portrait
    sleep(2)

    app.buttons["artboard.flow.back"].tap()
    XCTAssertTrue(board("doc").waitForExistence(timeout: 10), "back follows the walked path")

    app.buttons["artboard.flow.more"].tap()
    let map = app.buttons["artboard.flow.showMap"]
    XCTAssertTrue(map.waitForExistence(timeout: 5))
    map.tap()
    let jump = element("artboard.flow.map.comments")
    XCTAssertTrue(jump.waitForExistence(timeout: 10))
    sleep(1)
    shot("5-map")
    jump.tap()
    XCTAssertTrue(board("comments").waitForExistence(timeout: 10), "a map row jumps to its board")
    let close = app.webViews.buttons["Close"]
    XCTAssertTrue(close.waitForExistence(timeout: 30))
    close.tap()
    XCTAssertTrue(board("doc").waitForExistence(timeout: 10), "a hotspot under the dock band still takes the tap")

    app.buttons["artboard.flow.more"].tap()
    let canvas = app.buttons["artboard.flow.canvas"]
    XCTAssertTrue(canvas.waitForExistence(timeout: 5))
    canvas.tap()
    XCTAssertTrue(app.scrollViews["artboard.overview"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["artboard.overview.play"].exists)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(board("doc").waitForExistence(timeout: 10))

    app.buttons["artboard.flow.more"].tap()
    let restart = app.buttons["artboard.flow.restart"]
    XCTAssertTrue(restart.waitForExistence(timeout: 5))
    restart.tap()
    XCTAssertTrue(board("cold").waitForExistence(timeout: 10))
    let signIn = app.webViews.buttons["Sign in"]
    XCTAssertTrue(signIn.waitForExistence(timeout: 30))
    sleep(1)
    signIn.tap()
    XCTAssertTrue(board("locked").waitForExistence(timeout: 10), "a hotspot on a branch edge skips the branch sheet")
    XCTAssertFalse(element("artboard.flow.branch").exists)

    app.buttons["artboard.flow.more"].tap()
    let pager = app.buttons["artboard.flow.pager"]
    XCTAssertTrue(pager.waitForExistence(timeout: 5))
    pager.tap()
    XCTAssertTrue(app.collectionViews["artboard.pager"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.otherElements["artboard.flow"].exists)

    let overview = app.buttons["artboard.bar.overview"]
    waitHittable(overview)
    overview.tap()
    let play = app.buttons["artboard.overview.play"]
    XCTAssertTrue(play.waitForExistence(timeout: 10), "the canvas offers to play the flow")
    play.tap()
    XCTAssertTrue(app.otherElements["artboard.flow"].waitForExistence(timeout: 10))
  }

  private func board(_ id: String) -> XCUIElement {
    element("artboard.flow.board.\(id)")
  }

  private func element(_ id: String) -> XCUIElement {
    app.descendants(matching: .any)[id]
  }

  private func waitHittable(_ element: XCUIElement, timeout: TimeInterval = 15) {
    let found = expectation(for: NSPredicate(format: "exists == true AND hittable == true"), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func shot(_ name: String, screen: Bool = false) {
    let attachment = XCTAttachment(screenshot: screen ? XCUIScreen.main.screenshot() : app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
