import XCTest

@MainActor
final class DashboardUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testTheSignedInLibrary() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let retry = env["E2E_RETRY"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_RETRY from ios/scripts/seed-dashboard.ts run against a local Worker")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-dashboard.space.debug", ""]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()

    XCTAssertTrue(app.staticTexts["Retry policy"].waitForExistence(timeout: 20), "a signed-in launch lists the library")
    XCTAssertTrue(app.staticTexts["Recently updated"].exists)
    XCTAssertTrue(app.staticTexts["Unpublished"].exists, "a paid personal space lists the reserved draft")
    XCTAssertFalse(app.staticTexts["Team roadmap"].exists, "the team's artifacts stay in the team space")
    shot("d1-library")

    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 5))
    search.tap()
    search.typeText("retry")
    XCTAssertTrue(app.staticTexts["Retry policy"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["iOS dashboard"].exists, "search keeps only matching titles")
    shot("d2-search")

    search.buttons["Clear text"].tap()
    search.typeText("artideck://a/\(retry)")
    let openLink = app.staticTexts["Open this link"]
    XCTAssertTrue(openLink.waitForExistence(timeout: 5), "a pasted link is offered instead of results")
    shot("d3-link")
    openLink.tap()
    XCTAssertTrue(app.buttons["Comments"].waitForExistence(timeout: 30), "the link opens the document")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10), "back returns to the library with the search closed")
    XCTAssertTrue(app.staticTexts["iOS dashboard"].exists)

    app.buttons["library.filter"].tap()
    let artideck = app.staticTexts["innei/artideck"]
    XCTAssertTrue(artideck.waitForExistence(timeout: 5), "the project sheet lists the projects")
    shot("d4-projects")
    artideck.tap()
    XCTAssertTrue(app.staticTexts["Landing hero"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["Retry policy"].exists, "the project filter narrows the list")
    XCTAssertTrue(app.staticTexts["artideck"].exists, "the section is titled with the project")
    shot("d5-filtered")

    app.buttons["library.space"].tap()
    app.buttons["Acme"].tap()
    XCTAssertTrue(app.staticTexts["Team roadmap"].waitForExistence(timeout: 10), "switching space lists the team")
    XCTAssertFalse(app.staticTexts["Landing hero"].exists, "switching space clears the project filter's results")
    shot("d6-team")

    app.buttons["library.space"].tap()
    app.buttons["debug"].tap()
    XCTAssertTrue(app.staticTexts["Retry policy"].waitForExistence(timeout: 10))

    app.buttons["library.account"].tap()
    app.buttons["Sign out"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["Open from a link"].waitForExistence(timeout: 10), "signing out returns to the cold page")
    sleep(2)
    XCTAssertEqual(app.state, .runningForeground, "signing out stays in the app")
    shot("d7-signed-out")
  }

  func testAnUnpublishedArtifactWhileTheComputerIsOffline() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let id = env["E2E_DRAFT"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_DRAFT from ios/scripts/seed-dashboard.ts run against a local Worker with no hub online")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-dashboard.space.debug", ""]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()

    let draft = app.descendants(matching: .any)["library.row.\(id)"]
    XCTAssertTrue(draft.waitForExistence(timeout: 20))
    draft.tap()
    XCTAssertTrue(app.staticTexts["Not published yet"].waitForExistence(timeout: 30), "an unpublished document says why it is empty")
    XCTAssertTrue(app.buttons["Try again"].exists)
    shot("u1-unpublished-offline")
    app.buttons["live.capsule"].tap()
    if !app.buttons["Open in Safari"].waitForExistence(timeout: 3) { app.buttons["live.capsule"].tap() }
    XCTAssertTrue(app.buttons["Open in Safari"].waitForExistence(timeout: 5))
    XCTAssertFalse(
      app.staticTexts["The computer is offline. You are reading the published version."].exists,
      "the live menu does not promise a published version that does not exist"
    )
    shot("u2-unpublished-capsule")
  }

  func testAnUnpublishedVerifyReportOpensInTheWebViewer() throws {
    let env = ProcessInfo.processInfo.environment
    guard let origin = env["E2E_ORIGIN"], let token = env["E2E_TOKEN"], let verify = env["E2E_DRAFT_VERIFY"] else {
      throw XCTSkip("needs E2E_ORIGIN, E2E_TOKEN and E2E_DRAFT_VERIFY from ios/scripts/seed-dashboard.ts")
    }
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-dashboard.space.debug", ""]
    app.launchEnvironment = ["ARTIDECK_ORIGIN": origin, "ARTIDECK_TOKEN": token]
    app.launch()

    let row = app.descendants(matching: .any)["library.row.\(verify)"]
    XCTAssertTrue(row.waitForExistence(timeout: 20), "a paid personal space lists unpublished artifacts of every type")
    row.tap()
    XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30), "an unpublished verify report opens in the web viewer, not the native report")
    XCTAssertFalse(app.staticTexts["This report cannot be shown yet"].exists)
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
