import ArtideckDocument
import ArtideckKit
import Foundation

@MainActor
final class LiveDocument: LiveDocumentTransport {
  enum Failure: Error { case malformed }

  private final class Pause { var on = false }

  let connection: RelayConnection
  var onDocUpdate: ((Data) -> Void)?
  var onComments: ((CommentsPage) -> Void)?
  private let pause = Pause()
  /// The page of a document with pages this reads and writes; nil for the home page.
  private let page: String?

  init(link: ArtifactLink, token: String) {
    page = link.page
    var policy = RelayConnection.Policy()
    let pause = pause
    policy.paused = { pause.on }
    connection = RelayConnection(policy: policy) {
      URLSessionRelaySocket(request: Relay.viewerRequest(for: link, token: token))
    }
    connection.onEvent = { [weak self] event in self?.received(event) }
  }

  private func received(_ event: JSONValue) {
    switch event["type"]?.string {
    case "doc-update":
      guard event["artifact"] != nil, DocumentPages.isFor(event: event, page: page), let bytes = event["bytes"]?.string.flatMap({ Data(base64Encoded: $0) }) else { return }
      onDocUpdate?(bytes)
    case "doc-comments":
      if let page = CommentsPage.live(event["comments"]) { onComments?(page) }
    default:
      break
    }
  }

  var paused: Bool {
    get { pause.on }
    set { pause.on = newValue }
  }

  func state() async throws -> LiveDocumentState {
    let reply = try await connection.request(DocumentPages.relayRequest(["op": "state"], page: page))
    guard
      let lineage = reply["lineage"]?.string,
      let snapshot = reply["snapshot"]?.string.flatMap({ Data(base64Encoded: $0) })
    else { throw Failure.malformed }
    if let page = CommentsPage.live(reply["comments"]) { onComments?(page) }
    return LiveDocumentState(lineage: lineage, snapshot: snapshot)
  }

  func update(_ bytes: Data) async throws {
    _ = try await connection.request(DocumentPages.relayRequest([
      "op": "update",
      "bytes": .string(bytes.base64EncodedString()),
      "features": .array(["pending", "ask", "ref"]),
    ], page: page))
  }

  func comment(_ body: JSONValue) async throws -> JSONValue {
    try await connection.request(body)
  }

  func author() async -> RevisionAuthor? {
    guard
      let reply = try? await connection.request(["op": "meta"]),
      let name = reply["human"]?["name"]?.string
    else { return nil }
    return RevisionAuthor(name: name, avatar: reply["human"]?["avatar"]?.string)
  }
}
