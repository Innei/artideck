import Foundation

public struct BoardComments: Equatable, Sendable {
  public var threads: [CommentThread]
  public var stale: Set<String>
  public var listening: Bool

  public init(threads: [CommentThread], stale: Set<String>, listening: Bool) {
    self.threads = threads
    self.stale = stale
    self.listening = listening
  }

  static func read(file: JSONValue?, stale: JSONValue?, listening: JSONValue?) -> BoardComments? {
    guard let raw = file?["threads"], raw.array != nil, let data = try? raw.data(),
      let threads = try? JSONDecoder().decode([CommentThread].self, from: data)
    else { return nil }
    return BoardComments(threads: threads, stale: Set(stale?.array?.compactMap(\.string) ?? []), listening: listening == .bool(true))
  }

  public static func announced(_ event: JSONValue) -> BoardComments? {
    guard event["type"] == "board-comments" else { return nil }
    return read(file: event["comments"], stale: event["stale"], listening: event["listening"])
  }
}

public struct ArtboardLoad: Equatable, Sendable {
  public var payload: ArtboardPayload
  public var contentBase: String
  public var comments: BoardComments?
}

@MainActor
public final class ArtboardFeed {
  public enum Failure: Error { case malformed }

  public var onLoad: ((ArtboardLoad) -> Void)?
  public var onComments: ((BoardComments) -> Void)?
  public let connection: RelayConnection

  private let liveContentBase: () async -> String?
  private var loading = false
  private var again = false

  public init(connection: RelayConnection, liveContentBase: @escaping () async -> String?) {
    self.connection = connection
    self.liveContentBase = liveContentBase
  }

  public func start() {
    connection.onEvent = { [weak self] event in self?.received(event) }
    connection.onOnline = { [weak self] in self?.reload() }
    connection.start()
  }

  public func load() async throws -> ArtboardLoad {
    let meta = try await connection.request(["op": "meta"])
    guard let payload = ArtboardPayload(json: meta) else { throw Failure.malformed }
    let own = meta["contentBase"]?.string.flatMap { $0.hasPrefix("http://") || $0.hasPrefix("https://") ? $0 : nil }
    var contentBase = own
    if contentBase == nil { contentBase = await liveContentBase() }
    guard let contentBase else { throw Failure.malformed }
    let comments = BoardComments.read(file: meta["comments"], stale: meta["staleThreads"], listening: meta["listening"])
    return ArtboardLoad(payload: payload, contentBase: contentBase, comments: comments)
  }

  public func reload() {
    if loading {
      again = true
      return
    }
    loading = true
    Task { [weak self] in
      guard let self else { return }
      repeat {
        again = false
        if let load = try? await load() { onLoad?(load) }
      } while again
      loading = false
    }
  }

  @discardableResult
  public func comment(_ op: BoardOp) async throws -> BoardComments {
    let reply = try await connection.request(op.relayRequest)
    guard let comments = BoardComments.read(file: reply["comments"], stale: reply["stale"], listening: reply["listening"]) else {
      throw Failure.malformed
    }
    onComments?(comments)
    return comments
  }

  private func received(_ event: JSONValue) {
    if event["type"] == "change" { reload() }
    if let comments = BoardComments.announced(event) { onComments?(comments) }
  }
}
