@testable import LexicalListPlugin
import UIKit
import XCTest

final class ListMarkerAttributesTests: XCTestCase {
  func testAMarkerDoesNotTakeTheStyleOfInlineCodeOrALinkAtTheStartOfItsItem() {
    let body = UIFont.systemFont(ofSize: 17)
    let code = UIFont.monospacedSystemFont(ofSize: 15, weight: .regular)
    let first: [NSAttributedString.Key: Any] = [
      .font: code,
      .backgroundColor: UIColor.systemGray5,
      .link: URL(string: "https://example.com")!,
      .foregroundColor: UIColor.label,
    ]

    let marker = ListPlugin.markerAttributes(from: first, bodyFont: body)

    XCTAssertNil(marker[.backgroundColor])
    XCTAssertNil(marker[.link])
    XCTAssertEqual(marker[.font] as? UIFont, body)
    XCTAssertEqual(marker[.foregroundColor] as? UIColor, UIColor.label)
  }

  func testWithoutABodyFontTheMarkerKeepsTheItemFont() {
    let font = UIFont.systemFont(ofSize: 20)
    let marker = ListPlugin.markerAttributes(from: [.font: font], bodyFont: nil)
    XCTAssertEqual(marker[.font] as? UIFont, font)
  }
}
