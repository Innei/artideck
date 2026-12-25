import XCTest

/// A document with pages: a page link opens that page, the title switches pages, and the links at the
/// end of a page go to its neighbours. Needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTIFACT naming a published
/// document whose reading order is index, batch, send-now, box-crop, guest, brief, hub-push, dup-pi.
@MainActor
final class DocumentPagesUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testPagesSwitchFromTheTitleAndTheEndOfAPage() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_ARTIFACT"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_ARTIFACT naming a document with pages")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()
    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)/batch")))

    let switcher = app.buttons["document.pages"]
    XCTAssertTrue(switcher.waitForExistence(timeout: 30), "a document with pages shows its page switcher")
    waitFor(switcher, labelContains: "批量评论")
    shot("1-page-link")

    switcher.tap()
    let brief = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Brief'")).firstMatch
    XCTAssertTrue(brief.waitForExistence(timeout: 10), "the switcher lists the pages")
    shot("2-switcher-open")
    brief.tap()
    waitFor(switcher, labelContains: "Brief")
    shot("3-switched")

    let next = app.buttons["document.pager.next"]
    let body = app.textViews.firstMatch
    for _ in 0..<40 where !(next.exists && next.isHittable) { body.swipeUp() }
    XCTAssertTrue(next.isHittable, "the end of the page links to the next one")
    XCTAssertTrue(app.buttons["document.pager.previous"].exists, "and to the one before")
    shot("4-pager")
    next.tap()
    waitFor(switcher, labelContains: "hub")
    shot("5-next-page")

    app.open(try XCTUnwrap(URL(string: "artideck://a/\(id)")))
    waitFor(app.buttons["document.pages"], labelContains: "评论送达管线")
    XCTAssertFalse(app.buttons["document.pager.previous"].exists, "the first page has nothing before it")
    shot("6-home")
  }

  private func waitFor(_ element: XCUIElement, labelContains value: String, timeout: TimeInterval = 30) {
    let found = expectation(for: NSPredicate(format: "label CONTAINS %@", value), evaluatedWith: element)
    wait(for: [found], timeout: timeout)
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
