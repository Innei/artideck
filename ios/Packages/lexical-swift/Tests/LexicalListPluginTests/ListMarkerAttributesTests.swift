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

  func testACheckListItemShowsWhetherItIsDone() {
    XCTAssertEqual(ListItemNode.marker(for: .check, number: 1, checked: true), "\u{2611}\u{FE0E}")
    XCTAssertEqual(ListItemNode.marker(for: .check, number: 1, checked: false), "\u{2610}")
    XCTAssertEqual(ListItemNode.marker(for: .check, number: 1, checked: nil), "\u{2610}")
    XCTAssertEqual(ListItemNode.marker(for: .number, number: 3, checked: nil), "3.")
    XCTAssertEqual(ListItemNode.marker(for: .bullet, number: 1, checked: nil), "\u{2022}")
  }

  func testWithoutABodyFontTheMarkerKeepsTheItemFont() {
    let font = UIFont.systemFont(ofSize: 20)
    let marker = ListPlugin.markerAttributes(from: [.font: font], bodyFont: nil)
    XCTAssertEqual(marker[.font] as? UIFont, font)
  }
}
