@testable import ArtideckKit
import Foundation
import Synchronization
import Testing

private final class GatedTransport: HTTPTransport {
  private let state = Mutex<(gate: CheckedContinuation<Void, Never>?, open: Bool, body: Data)>((nil, false, Data()))

  init(body: String) {
    state.withLock { $0.body = Data(body.utf8) }
  }

  func release() {
    let gate = state.withLock { state in
      state.open = true
      defer { state.gate = nil }
      return state.gate
    }
    gate?.resume()
  }

  func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    await withCheckedContinuation { continuation in
      let open = state.withLock { state in
        if !state.open { state.gate = continuation }
        return state.open
      }
      if open { continuation.resume() }
    }
    let body = state.withLock { $0.body }
    return (body, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil)!)
  }
}

@MainActor
struct ArtboardStoreTests {
  private let payload: ArtboardPayload
  private let link = ArtifactLink(id: "ab12")
  private let published = "https://content.artideck.dev/ab12/7/1796515200.owner.sig/"
  private let liveBase = "https://content.artideck.dev/ab12/live/1796515200.owner.sig/"

  init() throws {
    let board = try JSONDecoder().decode(JSONValue.self, from: fixture("artboard.json"))
    let raw = try #require(board["payload"])
    payload = try #require(ArtboardPayload(json: raw))
  }

  private func store(_ transport: HTTPTransport) -> ArtboardStore {
    let client = CloudClient(origin: URL(string: "https://artideck.dev")!, transport: transport) { "token" }
    return ArtboardStore(link: link, payload: payload, contentBase: published, client: client, page: "r2", otherTitle: "其他")
  }

  private var liveComments: BoardComments {
    BoardComments(threads: [CommentThread(id: "live-1", anchor: ["page": "r2", "board": "layout-a", "x": 10, "y": 10], status: "open", statusAt: "2026-12-05T10:00:00.000Z", messages: [
      CommentMessage(id: "m1", author: .human, text: "live", at: "2026-12-05T10:00:00.000Z"),
    ])], stale: [], listening: true)
  }

  @Test func leavingLiveRestoresThePublishedBoards() async throws {
    let store = store(StubTransport(status: 200, json: #"{"threads":[],"canComment":true,"canRemove":false}"#))
    var live = payload
    live.versions["pages/r2/layout.html"] = 99
    store.goLive(payload: live, contentBase: liveBase, comments: liveComments) { _ in throw CancellationError() }
    #expect(store.contentBase == liveBase)
    await store.leaveLive()
    #expect(!store.live)
    #expect(store.contentBase == published)
    #expect(store.payload.versions["pages/r2/layout.html"] == payload.versions["pages/r2/layout.html"])
    #expect(!store.canRemove)
  }

  @Test func aCloudReadThatEndsAfterGoingLiveIsDropped() async throws {
    let transport = GatedTransport(body: #"{"threads":[],"canComment":false,"canRemove":false}"#)
    let store = store(transport)
    let loading = Task { await store.load() }
    await Task.yield()
    store.goLive(payload: payload, contentBase: liveBase, comments: liveComments) { _ in throw CancellationError() }
    transport.release()
    await loading.value
    #expect(store.model.threads.map(\.id) == ["live-1"])
    #expect(store.canAct && store.canRemove)
  }

  @Test func readsWhenASignedContentBaseExpires() {
    #expect(ArtboardStore.grantExpiry(published) == Date(timeIntervalSince1970: 1796515200))
    #expect(ArtboardStore.grantExpiry(liveBase) == Date(timeIntervalSince1970: 1796515200))
    #expect(ArtboardStore.grantExpiry("http://127.0.0.1:8765/") == nil)
  }

  @Test func renewsTheContentBaseBeforeItsGrantRunsOut() async throws {
    let soon = Int(Date.now.timeIntervalSince1970) + 120
    let renewed = "https://content.artideck.dev/ab12/7/\(soon + 3600).share.new/"
    let artifact = #"{"type":"artboard","title":"t","updatedAt":"2026-12-05T10:00:00.000Z","visibility":"private","owner":false,"access":"key","published":true,"contentBase":""# + renewed + #""}"#
    let transport = StubTransport(status: 200, json: artifact)
    let client = CloudClient(origin: URL(string: "https://artideck.dev")!, transport: transport) { "token" }
    let expiring = "https://content.artideck.dev/ab12/7/\(soon).share.old/"
    let store = ArtboardStore(link: link, payload: payload, contentBase: expiring, client: client, page: "r2", otherTitle: "其他")
    #expect(await store.renewIfExpiring())
    #expect(store.contentBase == renewed)
    #expect(await store.renewIfExpiring() == false)
    #expect(transport.requests.count == 1)
  }
}
