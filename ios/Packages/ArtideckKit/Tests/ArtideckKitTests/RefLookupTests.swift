@testable import ArtideckKit
import Foundation
import Testing

struct RefLookupTests {
  @Test func aVerifyReportReadsItsTitleAndWhetherItIsDone() async throws {
    let transport = StubTransport(status: 200, json: #"{"status":"ok","type":"verify","title":"iOS reader","tally":{"done":false,"rejected":1,"needYou":2}}"#)
    let client = CloudClient(transport: transport, token: { "tok" })
    let info = try await client.ref("eiRs0awdv4jSMcj255IyU")
    #expect(transport.requests.first?.url?.absoluteString == "https://artideck.dev/api/a/eiRs0awdv4jSMcj255IyU/ref")
    #expect(info == RefInfo(title: "iOS reader", verify: .reject))
  }

  @Test(arguments: [
    (#"{"done":true,"rejected":0}"#, RefInfo.Verify.pass),
    (#"{"done":false,"rejected":0}"#, RefInfo.Verify.pending),
    (#"{}"#, RefInfo.Verify.pending),
  ])
  func aVerifyStateFollowsTheTally(tally: String, state: RefInfo.Verify) async throws {
    let client = CloudClient(transport: StubTransport(status: 200, json: #"{"status":"ok","type":"verify","title":"t","tally":\#(tally)}"#), token: { nil })
    #expect(try await client.ref("x").verify == state)
  }

  @Test func anotherKindKeepsOnlyItsTitle() async throws {
    let client = CloudClient(transport: StubTransport(status: 200, json: #"{"status":"ok","type":"document","title":"Retry policy","blocks":{}}"#), token: { nil })
    #expect(try await client.ref("x") == RefInfo(title: "Retry policy", verify: nil))
  }

  @Test func aPrivateOrRemovedTargetHasNoTitle() async throws {
    for status in ["private", "gone", "unpublished"] {
      let client = CloudClient(transport: StubTransport(status: 200, json: #"{"status":"\#(status)"}"#), token: { nil })
      #expect(try await client.ref("x") == RefInfo(title: nil, verify: nil))
    }
  }
}
