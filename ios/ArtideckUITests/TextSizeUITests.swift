import XCTest

@MainActor
final class TextSizeUITests: XCTestCase {
  private var fixtures = ""

  override func setUpWithError() throws {
    continueAfterFailure = false
    fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "TextSizeFixtures").path
  }

  func testTextFollowsTheSystemSizeWithinTheAppRange() throws {
    func metaHeight(_ category: String) -> CGFloat {
      let app = launch(category, "verify")
      let title = app.staticTexts["verify.title"]
      XCTAssertTrue(title.waitForExistence(timeout: 15), "the report title shows at \(category)")
      shot(app, "verify-\(category)")
      return title.frame.height
    }
    let extraSmall = metaHeight("XS")
    let small = metaHeight("S")
    let standard = metaHeight("L")
    let largest = metaHeight("AccessibilityL")
    let beyond = metaHeight("AccessibilityXXXL")
    XCTAssertEqual(extraSmall, small, "text stops shrinking at the app minimum")
    XCTAssertLessThan(small, standard, "text grows from the minimum to the default")
    XCTAssertLessThan(standard, largest, "text grows from the default to the maximum")
    XCTAssertEqual(largest, beyond, "text stops growing at the app maximum")
  }

  func testScreensAtBothEndsOfTheRange() throws {
    for category in ["S", "AccessibilityL"] {
      for fixture in ["document", "artboard", "flow"] {
        let app = launch(category, fixture)
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 15) || app.otherElements["artboard.flow"].exists)
        sleep(3)
        shot(app, "\(fixture)-\(category)")
        if fixture == "flow" {
          XCTAssertTrue(app.buttons["artboard.flow.more"].waitForExistence(timeout: 10), "a page with edges opens in the flow player")
          app.buttons["artboard.flow.more"].tap()
          sleep(1)
          shot(app, "flow-menu-\(category)")
        }
      }
    }
  }

  private func launch(_ category: String, _ fixture: String) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = [
      "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(category)",
    ]
    app.launchEnvironment = ["ARTIDECK_FIXTURE": "\(fixtures)/\(fixture).json"]
    app.launch()
    return app
  }

  private func shot(_ app: XCUIApplication, _ name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
