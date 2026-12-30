import XCTest

/// Fixture documents open in the web viewer built into the app, with the native bar around it.
@MainActor
final class DocumentWebUITests: XCTestCase {
  private var fixtures = ""
  private var app: XCUIApplication!

  override func setUpWithError() throws {
    continueAfterFailure = false
    fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "TextSizeFixtures").path
  }

  func testADocumentOpensInTheBuiltInViewerAndTheOutlineScrollsIt() throws {
    launch("catalog")
    XCTAssertTrue(app.webViews.staticTexts["Document 节点目录"].waitForExistence(timeout: 20), "the page draws the document")
    let outline = app.buttons["document.outline"]
    XCTAssertTrue(outline.waitForExistence(timeout: 10), "the bar has the outline")
    wait(for: [expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: outline)], timeout: 10)
    shot("1-document")
    outline.tap()
    let target = "代码块 code-block"
    let item = app.buttons[target]
    XCTAssertTrue(item.waitForExistence(timeout: 5), "the outline lists the page's headings")
    shot("2-outline")
    item.tap()
    let heading = app.webViews.staticTexts[target]
    wait(for: [expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: heading)], timeout: 10)
    shot("3-scrolled")
  }

  func testVerifyEvidenceShowsItsTableNatively() throws {
    launch("verify")
    XCTAssertTrue(app.staticTexts["verify.title"].waitForExistence(timeout: 15))
    for claim in ["ruling-pi", "rulings"] {
      let toggle = app.buttons["verify.evidence.\(claim)"]
      for _ in 0..<15 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
      XCTAssertTrue(toggle.isHittable, "\(claim) folds its evidence")
      toggle.tap()
    }
    shot("4-verify-evidence")
    app.swipeUp()
    shot("5-verify-table")
    XCTAssertTrue(found("Pi 扩展原来也是每秒读订阅文件").exists, "a paragraph of evidence draws")
    XCTAssertTrue(found("第一次 start 时 hub 命令返回前不存在").exists, "the evidence table draws its cells")
    XCTAssertEqual(app.webViews.count, 0, "verify draws without a web view")
  }

  private func found(_ text: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
  }

  private func launch(_ fixture: String) {
    app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = ["ARTIDECK_FIXTURE": "\(fixtures)/\(fixture).json"]
    app.launch()
  }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
