import XCTest

@MainActor
final class ArtboardUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testAnArtboardIsVerifiedChosenSubmittedAndCommented() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_ARTBOARD"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTBOARD from ios/scripts/seed-artboard.ts published to a local Worker")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))

    let pager = app.collectionViews["artboard.pager"]
    XCTAssertTrue(pager.waitForExistence(timeout: 30), "an artboard opens in the native pager")
    let title = app.staticTexts["artboard.bar.title"]
    let action = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'artboard.bar.action.'")).firstMatch
    waitFor(title, label: "Layout", timeout: 30)
    shot("1-opened-on-newest-round")
    let list = app.tables["artboard.questions"]
    app.buttons["artboard.bar.questions"].tap()
    XCTAssertTrue(list.waitForExistence(timeout: 10), "the question list opens")
    list.staticTexts["Home screen"].tap()
    waitFor(title, label: "Home screen", timeout: 20)
    waitFor(action, state: "pending")
    action.tap()
    waitFor(action, state: "passed", timeout: 20)
    action.tap()
    waitFor(action, state: "pending", timeout: 20)
    action.tap()
    waitFor(action, state: "passed", timeout: 20)
    shot("2-passed")

    pager.swipeLeft()
    pager.swipeLeft()
    waitFor(title, label: "Empty state")
    app.buttons["artboard.bar.reject"].tap()
    let reason = app.textFields["artboard.reject.reason"]
    XCTAssertTrue(reason.waitForExistence(timeout: 5), "rejecting asks for a reason")
    reason.typeText("e2e spacing")
    app.alerts.buttons.element(boundBy: 1).tap()
    waitFor(action, state: "rejected", timeout: 20)
    shot("3-rejected")

    app.buttons["artboard.bar.questions"].tap()
    XCTAssertTrue(list.waitForExistence(timeout: 10))
    list.staticTexts["Layout"].tap()
    waitFor(title, label: "Layout", timeout: 20)
    waitFor(action, state: "choose")
    pager.swipeLeft()
    pager.swipeRight()
    pager.swipeLeft()
    shot("4-swiped")
    action.tap()
    waitFor(title, label: "Color", timeout: 20)
    shot("5-advanced")

    let tweaks = app.buttons["artboard.bar.tweaks"]
    XCTAssertTrue(tweaks.waitForExistence(timeout: 20), "a board that declares parameters shows the tweaks button")
    let board = app.webViews.element(boundBy: 0)
    XCTAssertEqual(pixels(of: board, near: (228, 87, 46)), 0, "the board starts without the coral accent")
    tweaks.tap()
    let coral = app.tables["artboard.tweaks"].buttons["Coral"]
    XCTAssertTrue(coral.waitForExistence(timeout: 10), "the tweak panel lists the declared colour options")
    coral.tap()
    XCTAssertTrue(coral.isSelected, "the picked swatch is marked")
    shot("6-tweaked")
    app.buttons["artboard.tweaks.close"].tap()
    sleep(1)
    XCTAssertGreaterThan(pixels(of: board, near: (228, 87, 46)), 200, "the board repaints in the picked colour")

    action.tap()
    waitFor(action, state: "submit", timeout: 20)
    action.tap()
    waitFor(action, state: "submitted", timeout: 20)
    action.tap()
    waitFor(action, state: "submit", timeout: 20)
    action.tap()
    waitFor(action, state: "submitted", timeout: 20)
    shot("7-submitted")

    app.buttons["artboard.bar.overview"].tap()
    let overview = app.scrollViews["artboard.overview"]
    XCTAssertTrue(overview.waitForExistence(timeout: 10), "the canvas overview opens")
    overview.pinch(withScale: 0.1, velocity: -5)
    let ghost = app.buttons["artboard.overview.cta-ghost"]
    XCTAssertTrue(ghost.waitForExistence(timeout: 10), "the overview shows every board of the page")
    shot("8-overview")
    ghost.tap()
    waitFor(title, label: "Call to action", timeout: 20)
    XCTAssertTrue(app.descendants(matching: .any)["artboard.page.cta-ghost"].waitForExistence(timeout: 5), "the pager lands on the tapped board")
    sleep(2)
    XCTAssertTrue(app.descendants(matching: .any)["artboard.page.cta-ghost"].isHittable, "the pager stays on the tapped board")
    waitFor(action, state: "closed")
    shot("9-closed-round")

    app.buttons["artboard.bar.comments"].tap()
    let markItem = app.buttons["artboard.mark.action"]
    XCTAssertTrue(markItem.waitForExistence(timeout: 5), "the comments menu offers marking an area")
    markItem.tap()
    let overlay = app.otherElements["artboard.mark.overlay"]
    XCTAssertTrue(overlay.waitForExistence(timeout: 5), "marking covers the board")
    let start = overlay.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3))
    start.press(forDuration: 0.1, thenDragTo: overlay.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)))
    let send = app.buttons["Send"]
    XCTAssertTrue(send.waitForExistence(timeout: 10), "a marked area opens the composer")
    app.typeText("e2e box")
    shot("10-marking")
    send.tap()
    let pin = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'artboard.pin.'")).firstMatch
    XCTAssertTrue(pin.waitForExistence(timeout: 20), "the boxed comment shows as a numbered pin on the board")
    shot("11-pinned")
  }

  func testAPinchedBoardFillsTheScreenAndGoesBackToItsCard() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_ARTBOARD"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTBOARD")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)?board=layout-row")))
    let title = app.staticTexts["artboard.bar.title"]
    waitFor(title, label: "Layout", timeout: 30)
    let board = app.webViews.element(boundBy: 0)
    XCTAssertTrue(board.waitForExistence(timeout: 30))
    sleep(3)
    let paper = (244, 239, 230)
    let screen = app.windows.firstMatch
    let whole = pixels(of: screen, near: (0, 0, 0), within: 256)
    let resting = pixels(of: screen, near: paper, within: 6)
    shot("zoom-1-card")
    XCTAssertLessThan(Double(resting), Double(whole) * 0.75, "at rest the board is a card")

    board.pinch(withScale: 3, velocity: 3)
    sleep(1)
    shot("zoom-2-screen")
    XCTAssertGreaterThan(Double(pixels(of: screen, near: paper, within: 6)), Double(whole) * 0.9, "zoomed in, the board covers the screen")
    XCTAssertFalse(title.isHittable, "the bar is out of the way")

    board.pinch(withScale: 0.2, velocity: -3)
    sleep(1)
    shot("zoom-3-back")
    XCTAssertTrue(title.isHittable, "the bar is back")
    XCTAssertEqual(Double(pixels(of: screen, near: paper, within: 6)), Double(resting), accuracy: Double(resting) * 0.02, "the board is back in its card")
    app.collectionViews["artboard.pager"].swipeLeft()
    XCTAssertTrue(app.descendants(matching: .any)["artboard.page.layout-wall"].waitForExistence(timeout: 5), "and the pager swipes again")
  }

  func testBoardsFollowRotation() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_ARTBOARD"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTBOARD")
    }
    app = XCUIApplication()
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))
    let board = app.webViews.element(boundBy: 0)
    XCTAssertTrue(board.waitForExistence(timeout: 30))
    sleep(2)
    let portrait = board.frame.width
    XCUIDevice.shared.orientation = .landscapeLeft
    addTeardownBlock { XCUIDevice.shared.orientation = .portrait }
    sleep(3)
    shot("rotated")
    XCTAssertGreaterThan(app.webViews.element(boundBy: 0).frame.width, portrait + 200, "the board widens with the screen")
  }

  private func pixels(of element: XCUIElement, near color: (Int, Int, Int), within reach: Int = 30) -> Int {
    guard let image = element.screenshot().image.cgImage else { return 0 }
    let width = image.width, height = image.height
    var data = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
      guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    guard drawn else { return 0 }
    var count = 0
    for offset in stride(from: 0, to: data.count, by: 4) where abs(Int(data[offset]) - color.0) < reach && abs(Int(data[offset + 1]) - color.1) < reach && abs(Int(data[offset + 2]) - color.2) < reach {
      count += 1
    }
    return count
  }

  private func waitFor(_ element: XCUIElement, label: String, timeout: TimeInterval = 10) {
    let found = expectation(for: NSPredicate(format: "label == %@", label), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func waitFor(_ element: XCUIElement, state value: String, timeout: TimeInterval = 10) {
    let found = expectation(for: NSPredicate(format: "identifier == %@", "artboard.bar.action.\(value)"), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
