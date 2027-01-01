import Foundation

/// What a person decides on a verify report: a verdict on a claim, a waiver for a gap, or taking back a pass or
/// a waiver. The same ops the web viewer sends (`VerifyHumanOp`).
public enum VerifyOp: Equatable, Sendable {
  case verdict(claim: String, verdict: VerifyVerdict, text: String, hash: String?)
  case waive(gap: String, text: String)
  case undo(threadId: String)

  public enum Kind: Sendable { case verdict, waive, undo }

  /// A pass carries the hash of the evidence it was given on, and "Pass" for its text, as on the web.
  public static func pass(claim: String, hashes: [String: String]) -> VerifyOp {
    .verdict(claim: claim, verdict: .pass, text: "Pass", hash: hashes["claim:\(claim)"])
  }

  public static func reject(claim: String, text: String, hashes: [String: String]) -> VerifyOp {
    .verdict(claim: claim, verdict: .reject, text: text, hash: hashes["claim:\(claim)"])
  }

  public var kind: Kind {
    switch self {
    case .verdict: .verdict
    case .waive: .waive
    case .undo: .undo
    }
  }

  var body: JSONValue {
    switch self {
    case .verdict(let claim, let verdict, let text, let hash):
      var body: [String: JSONValue] = ["op": "verdict", "claim": .string(claim), "verdict": .string(verdict.rawValue), "text": .string(text)]
      if let hash { body["hash"] = .string(hash) }
      return .object(body)
    case .waive(let gap, let text):
      return ["op": "waive", "gap": .string(gap), "text": .string(text)]
    case .undo(let threadId):
      return ["op": "undo", "threadId": .string(threadId)]
    }
  }

  /// The relay request that runs this op on the owner's hub: its report route, named by the Cloud id.
  public func hubRequest(artifact id: String) -> JSONValue {
    let segment = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? id
    return ["op": "api", "method": "POST", "path": .string("/api/verify/\(segment)/comments"), "body": body]
  }
}

public enum VerifyChannel: Equatable, Sendable {
  case hub, cloud
}

/// Where a report's ops can go right now. The owner's hub takes every op; without it Cloud takes verdicts only,
/// like the web's Cloud viewer, so waivers and undo are not offered then.
public struct VerifyReach: Equatable, Sendable {
  public var hub: Bool
  public var cloud: Bool

  public init(hub: Bool, cloud: Bool) {
    self.hub = hub
    self.cloud = cloud
  }

  public func channel(for kind: VerifyOp.Kind) -> VerifyChannel? {
    if hub { return .hub }
    return cloud && kind == .verdict ? .cloud : nil
  }

  public func offers(_ kind: VerifyOp.Kind) -> Bool { channel(for: kind) != nil }
}

/// A report's verdict threads and the ones its evidence has since outgrown, as the hub or a post left them.
public struct VerifyJudged: Equatable, Sendable {
  public var threads: [VerifyThread]
  public var stale: Set<String>

  public init(threads: [VerifyThread], stale: Set<String>) {
    self.threads = threads
    self.stale = stale
  }

  /// The hub's answer to an op, or the meta it pushes: `{comments: {threads}, stale}`.
  static func read(_ json: JSONValue?) -> VerifyJudged? {
    guard let json, let data = try? JSONEncoder().encode(json["comments"] ?? .null),
      let comments = try? JSONDecoder().decode(VerifyPayload.Comments.self, from: data)
    else { return nil }
    return VerifyJudged(threads: comments.threads, stale: Set(json["stale"]?.array?.compactMap(\.string) ?? []))
  }

  /// A `report-comments` message the hub sends every page when a report's threads change.
  public static func announced(_ event: JSONValue) -> VerifyJudged? {
    guard event["type"] == "report-comments" else { return nil }
    return read(event)
  }

  /// The thread an undo takes back: the live pass on a claim or waiver of a gap, if the hub wrote it.
  public func undoable(claim: String? = nil, gap: String? = nil) -> String? {
    let own = threads.filter { thread in
      guard thread.alive, !thread.id.hasPrefix(Self.cloudPrefix) else { return false }
      if let claim { return thread.anchor.claim == claim && thread.anchor.verdict == .pass }
      if let gap { return thread.anchor.gap == gap && thread.anchor.waive }
      return false
    }
    return ClaimState.oldestFirst(own).last?.id
  }

  static let cloudPrefix = "cloud-verdict-"

  /// Cloud answers a verdict without the threads, so the one just posted is added here, as the web does.
  mutating func posted(claim: String, verdict: VerifyVerdict, text: String, at: String) {
    let id = "\(Self.cloudPrefix)\(threads.count)"
    threads.append(VerifyThread(
      id: id,
      anchor: VerifyAnchor(claim: claim, verdict: verdict),
      status: verdict == .reject ? "open" : "resolved",
      statusAt: at,
      messages: [VerifyMessage(id: "\(id)-0", author: "human", text: text, at: at)]
    ))
  }
}

/// Sends a report's ops through whichever channel can carry them and keeps the threads they leave.
@MainActor
public final class VerifySender {
  public private(set) var judged: VerifyJudged
  public var reach: VerifyReach
  private let id: String
  private let hub: (JSONValue) async throws -> JSONValue
  private let cloud: (VerifyOp) async throws -> Void
  private let now: () -> String

  public init(
    artifact id: String,
    judged: VerifyJudged,
    reach: VerifyReach,
    hub: @escaping (JSONValue) async throws -> JSONValue,
    cloud: @escaping (VerifyOp) async throws -> Void,
    now: @escaping () -> String = { ISO8601DateFormatter().string(from: Date()) }
  ) {
    self.id = id
    self.judged = judged
    self.reach = reach
    self.hub = hub
    self.cloud = cloud
    self.now = now
  }

  /// Whether the op got through; the threads change only when it did.
  public func send(_ op: VerifyOp) async -> Bool {
    switch reach.channel(for: op.kind) {
    case .hub:
      guard let reply = try? await hub(op.hubRequest(artifact: id)), reply["status"]?.number == 200,
        let next = VerifyJudged.read(reply["body"])
      else { return false }
      judged = next
      return true
    case .cloud:
      guard case .verdict(let claim, let verdict, let text, _) = op, (try? await cloud(op)) != nil else { return false }
      judged.posted(claim: claim, verdict: verdict, text: text, at: now())
      return true
    case nil:
      return false
    }
  }

  /// Takes the threads the hub announced for this report.
  public func received(_ event: JSONValue) -> Bool {
    guard let next = VerifyJudged.announced(event), next != judged else { return false }
    judged = next
    return true
  }
}
