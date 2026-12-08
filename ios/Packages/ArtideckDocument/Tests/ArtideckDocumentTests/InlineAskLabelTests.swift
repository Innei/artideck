import ArtideckKit
@testable import ArtideckDocument
import Testing

struct InlineAskLabelTests {
  private let options: JSONValue = [
    ["value": "email", "label": "Email"],
    ["value": "slack", "label": "Slack"],
    ["value": "sms", "label": "SMS"],
  ]

  @Test func aCombinedRecommendationShowsEveryRecommendedOption() {
    let node: JSONValue = ["askId": "notify", "recommend": "email slack", "combine": [["email", "slack", "sms"]], "options": options]
    #expect(InlineLabels.ask(node) == "Email + Slack")
  }

  @Test func aSingleRecommendationShowsThatOption() {
    let node: JSONValue = ["askId": "notify", "recommend": "sms", "options": options]
    #expect(InlineLabels.ask(node) == "SMS")
  }

  @Test func withoutARecommendationEveryOptionIsListed() {
    let node: JSONValue = ["askId": "notify", "options": options]
    #expect(InlineLabels.ask(node) == "Email / Slack / SMS")
  }

  @Test func aRecommendationNamingNoOptionFallsBackToTheList() {
    let node: JSONValue = ["askId": "notify", "recommend": "fax", "options": options]
    #expect(InlineLabels.ask(node) == "Email / Slack / SMS")
  }
}
