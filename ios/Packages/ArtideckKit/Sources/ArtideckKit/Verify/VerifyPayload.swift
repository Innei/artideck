import Foundation

public enum VerifyJudge: String, Sendable, Decodable {
  case agent, human
}

public enum VerifyVerdict: String, Sendable, Decodable {
  case pass, reject
}

public enum VerifyEvidence: Equatable, Sendable, Decodable {
  case output(src: String, missing: Bool)
  case rich(xml: String)

  private enum Keys: String, CodingKey {
    case kind, src, missing, xml
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    if try container.decode(String.self, forKey: .kind) == "output" {
      self = .output(
        src: try container.decode(String.self, forKey: .src),
        missing: try container.decodeIfPresent(Bool.self, forKey: .missing) ?? false
      )
    } else {
      self = .rich(xml: try container.decodeIfPresent(String.self, forKey: .xml) ?? "")
    }
  }

  public var kind: String {
    switch self {
    case .output: "output"
    case .rich: "rich"
    }
  }
}

public struct VerifyClaim: Equatable, Sendable, Decodable {
  public let id: String
  public let title: String
  public let judge: VerifyJudge
  public let result: String?
  public let from: String?
  public let capturedAt: String?
  public let ask: String?
  public let evidence: [VerifyEvidence]
  public let unmatched: [String]

  public init(
    id: String,
    title: String,
    judge: VerifyJudge,
    result: String? = nil,
    from: String? = nil,
    capturedAt: String? = nil,
    ask: String? = nil,
    evidence: [VerifyEvidence],
    unmatched: [String] = []
  ) {
    self.id = id
    self.title = title
    self.judge = judge
    self.result = result
    self.from = from
    self.capturedAt = capturedAt
    self.ask = ask
    self.evidence = evidence
    self.unmatched = unmatched
  }

  private enum Keys: String, CodingKey {
    case id, title, judge, result, from, capturedAt, ask, evidence, unmatched
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    self.init(
      id: try container.decode(String.self, forKey: .id),
      title: try container.decode(String.self, forKey: .title),
      judge: try container.decode(VerifyJudge.self, forKey: .judge),
      result: try container.decodeIfPresent(String.self, forKey: .result),
      from: try container.decodeIfPresent(String.self, forKey: .from),
      capturedAt: try container.decodeIfPresent(String.self, forKey: .capturedAt),
      ask: try container.decodeIfPresent(String.self, forKey: .ask),
      evidence: try container.decode([VerifyEvidence].self, forKey: .evidence),
      unmatched: try container.decodeIfPresent([String].self, forKey: .unmatched) ?? []
    )
  }
}

public struct VerifyGap: Equatable, Sendable, Decodable {
  public let id: String
  public let title: String
  public let why: String
  public let needs: String

  public init(id: String, title: String, why: String, needs: String) {
    self.id = id
    self.title = title
    self.why = why
    self.needs = needs
  }
}

public struct VerifyArtboardRow: Equatable, Sendable, Decodable {
  public let artboard: String
  public let group: String

  var key: String { "\(artboard)/\(group)" }
}

public struct VerifyReportRow: Equatable, Sendable, Decodable {
  public let verify: String
}

public enum VerifyItem: Equatable, Sendable, Decodable {
  case claim(VerifyClaim)
  case gap(VerifyGap)
  case row(VerifyArtboardRow)
  case report(VerifyReportRow)
  case other(String)

  private enum Keys: String, CodingKey {
    case kind
  }

  public init(from decoder: Decoder) throws {
    let kind = try decoder.container(keyedBy: Keys.self).decode(String.self, forKey: .kind)
    switch kind {
    case "claim": self = .claim(try VerifyClaim(from: decoder))
    case "gap": self = .gap(try VerifyGap(from: decoder))
    case "row": self = .row(try VerifyArtboardRow(from: decoder))
    case "report": self = .report(try VerifyReportRow(from: decoder))
    default: self = .other(kind)
    }
  }
}

public struct VerifyReport: Equatable, Sendable, Decodable {
  public let title: String
  public let intro: String?
  public let items: [VerifyItem]
}

public struct VerifyAnchor: Equatable, Sendable, Decodable {
  public let claim: String?
  public let gap: String?
  public let verdict: VerifyVerdict?
  public let waive: Bool

  public init(claim: String? = nil, gap: String? = nil, verdict: VerifyVerdict? = nil, waive: Bool = false) {
    self.claim = claim
    self.gap = gap
    self.verdict = verdict
    self.waive = waive
  }

  private enum Keys: String, CodingKey {
    case claim, gap, verdict, waive
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    self.init(
      claim: try container.decodeIfPresent(String.self, forKey: .claim),
      gap: try container.decodeIfPresent(String.self, forKey: .gap),
      verdict: try container.decodeIfPresent(VerifyVerdict.self, forKey: .verdict),
      waive: try container.decodeIfPresent(Bool.self, forKey: .waive) ?? false
    )
  }
}

public struct VerifyMessage: Equatable, Sendable, Decodable {
  public let id: String
  public let author: String
  public let name: String?
  public let text: String
  public let at: String
  public let deleted: Bool

  public init(id: String, author: String, name: String? = nil, text: String, at: String, deleted: Bool = false) {
    self.id = id
    self.author = author
    self.name = name
    self.text = text
    self.at = at
    self.deleted = deleted
  }

  private enum Keys: String, CodingKey {
    case id, author, name, text, at, deleted
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    self.init(
      id: try container.decode(String.self, forKey: .id),
      author: try container.decode(String.self, forKey: .author),
      name: try container.decodeIfPresent(String.self, forKey: .name),
      text: try container.decode(String.self, forKey: .text),
      at: try container.decode(String.self, forKey: .at),
      deleted: try container.decodeIfPresent(Bool.self, forKey: .deleted) ?? false
    )
  }
}

public struct VerifyThread: Equatable, Sendable, Decodable {
  public let id: String
  public let anchor: VerifyAnchor
  public let status: String
  public let statusAt: String
  public let messages: [VerifyMessage]

  public init(id: String, anchor: VerifyAnchor, status: String, statusAt: String, messages: [VerifyMessage]) {
    self.id = id
    self.anchor = anchor
    self.status = status
    self.statusAt = statusAt
    self.messages = messages
  }

  var alive: Bool { messages.contains { !$0.deleted } }
  var openedAt: String { messages.first?.at ?? statusAt }
}

public struct VerifyRowState: Equatable, Sendable, Decodable {
  public let artboard: String
  public let group: String
  public let state: String
  public let to: String?
}

public struct VerifyReportLink: Equatable, Sendable, Decodable {
  public let verify: String
  public let to: String?
}

public struct VerifyPayload: Sendable, Decodable {
  public let title: String
  public let report: VerifyReport?
  public let rich: [String: [JSONValue]]
  public let versions: [String: Double]
  public let lines: [String: Int]
  public let warnings: [String]
  public var threads: [VerifyThread]
  public var stale: Set<String>
  public let rows: [VerifyRowState]
  public let reports: [VerifyReportLink]
  /// What each claim's (`claim:<id>`) and gap's (`gap:<id>`) evidence hashed to when it was published; a verdict
  /// carries its claim's so the hub can tell a verdict on older evidence.
  public let hashes: [String: String]

  private enum Keys: String, CodingKey {
    case title, report, rich, versions, lines, warnings, comments, stale, rows, reports, hashes
  }

  struct Comments: Decodable {
    let threads: [VerifyThread]
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
    report = try container.decodeIfPresent(VerifyReport.self, forKey: .report)
    rich = try container.decodeIfPresent([String: [JSONValue]].self, forKey: .rich) ?? [:]
    versions = try container.decodeIfPresent([String: Double].self, forKey: .versions) ?? [:]
    lines = try container.decodeIfPresent([String: Int].self, forKey: .lines) ?? [:]
    warnings = try container.decodeIfPresent([String].self, forKey: .warnings) ?? []
    threads = try container.decodeIfPresent(Comments.self, forKey: .comments)?.threads ?? []
    stale = Set(try container.decodeIfPresent([String].self, forKey: .stale) ?? [])
    rows = try container.decodeIfPresent([VerifyRowState].self, forKey: .rows) ?? []
    reports = try container.decodeIfPresent([VerifyReportLink].self, forKey: .reports) ?? []
    hashes = try container.decodeIfPresent([String: String].self, forKey: .hashes) ?? [:]
  }

  public init(json: JSONValue) throws {
    self = try JSONDecoder().decode(VerifyPayload.self, from: JSONEncoder().encode(json))
  }

  public func richStates(for key: String) -> [JSONValue] {
    (rich[key] ?? []).filter { $0 != .null }
  }
}
