import Foundation

public struct RefInfo: Equatable, Sendable {
  public enum Verify: Equatable, Sendable {
    case pass, reject, pending
  }

  public let title: String?
  public let verify: Verify?

  public init(title: String?, verify: Verify?) {
    self.title = title
    self.verify = verify
  }
}

extension CloudClient {
  public func ref(_ id: String) async throws(CloudError) -> RefInfo {
    let body: RefBody = try await get("/api/a/\(id)/ref")
    guard body.status == "ok" else { return RefInfo(title: nil, verify: nil) }
    guard body.type == "verify" else { return RefInfo(title: body.title, verify: nil) }
    let verify: RefInfo.Verify = body.tally?.done == true ? .pass : (body.tally?.rejected ?? 0) > 0 ? .reject : .pending
    return RefInfo(title: body.title, verify: verify)
  }
}

private struct RefBody: Decodable {
  struct Tally: Decodable {
    let done: Bool?
    let rejected: Int?
  }

  let status: String
  let type: String?
  let title: String?
  let tally: Tally?
}
