@testable import ArtideckKit
import Foundation
import Testing

struct RelayFrameTests {
  @Test func aRequestIsTheViewerFrameTheRelayExpects() throws {
    let text = RelayFrame.request(rid: 7, body: ["op": "state"])
    let frame = try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    #expect(frame == ["t": "request", "rid": 7, "body": ["op": "state"]])
  }

  @Test func updatesDecodeIntoPresenceRepliesAndEvents() {
    #expect(RelayUpdate.decode(#"{"t":"presence","online":true,"version":"1.123.0","documentFormat":3,"daemon":true,"machine":"MacBook Pro","hosts":[]}"#)
      == .presence(RelayPresence(online: true, version: "1.123.0", documentFormat: 3, daemon: true, machine: "MacBook Pro")))
    #expect(RelayUpdate.decode(#"{"t":"presence","online":false,"version":null}"#) == .presence(.offline))
    #expect(RelayUpdate.decode(#"{"t":"reply","rid":2,"body":{"ok":true,"data":{"n":1}}}"#) == .reply(rid: 2, result: .success(["n": 1])))
    #expect(RelayUpdate.decode(#"{"t":"reply","rid":3,"body":{"ok":false,"error":"not served"}}"#) == .reply(rid: 3, result: .failure(.refused("not served"))))
    #expect(RelayUpdate.decode(#"{"t":"error","rid":4,"error":"too large"}"#) == .reply(rid: 4, result: .failure(.refused("too large"))))
    #expect(RelayUpdate.decode(#"{"t":"event","body":{"type":"changed"}}"#) == .event(["type": "changed"]))
    #expect(RelayUpdate.decode(#"{"t":"later"}"#) == nil)
    #expect(RelayUpdate.decode("pong") == nil)
  }

  @Test func rejectionsReadTheirReason() {
    #expect(RelayPresence.rejection(for: "Daily limit reached") == .paused)
    #expect(RelayPresence.rejection(for: "subscription required") == .subscription)
    #expect(RelayPresence.rejection(for: "too many viewers") == .full)
  }

  @Test func theViewerSocketCarriesTheAppTokenAndClosesOnRejection() {
    let request = Relay.viewerRequest(for: ArtifactLink(id: "abc123"), token: "tok")
    #expect(request.url?.absoluteString == "wss://artideck.dev/api/relay/a/abc123?reject=close")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer tok")
  }
}

@MainActor
final class Outcome {
  var result: Result<JSONValue, RelayError>?
}

@MainActor
struct RelayConnectionTests {
  let clock = ManualClock()
  func settle() async {
    for _ in 0..<5 { await Task.yield() }
  }

  func send(_ relay: RelayConnection, _ body: JSONValue) -> Outcome {
    let outcome = Outcome()
    Task {
      do throws(RelayError) { outcome.result = .success(try await relay.request(body)) } catch { outcome.result = .failure(error) }
    }
    return outcome
  }

  func connection(policy: RelayConnection.Policy? = nil, made: @escaping (FakeSocket) -> Void) -> RelayConnection {
    RelayConnection(policy: policy, scheduler: clock, now: { [clock] in clock.now }) {
      let socket = FakeSocket()
      made(socket)
      return socket
    }
  }

  @Test func repliesFindTheirRequestsWhateverTheOrder() async throws {
    var sockets: [FakeSocket] = []
    let relay = connection { sockets.append($0) }
    relay.start()
    sockets[0].opened()
    let first = send(relay, ["op": "state"])
    let second = send(relay, ["op": "meta"])
    await settle()
    await settle()
    let rids = sockets[0].requests.map { ($0["body"]?["op"]?.string ?? "", Int($0["rid"]?.number ?? 0)) }
    let byOp = Dictionary(uniqueKeysWithValues: rids)
    sockets[0].receive(#"{"t":"reply","rid":\#(byOp["meta"]!),"body":{"ok":true,"data":"m"}}"#)
    sockets[0].receive(#"{"t":"reply","rid":\#(byOp["state"]!),"body":{"ok":true,"data":"s"}}"#)
    await settle()
    #expect(first.result == .success("s"))
    #expect(second.result == .success("m"))
  }

  @Test func requestsBeforeTheSocketOpensAreSentWhenItDoes() async throws {
    var sockets: [FakeSocket] = []
    let relay = connection { sockets.append($0) }
    relay.start()
    let reply = send(relay, ["op": "state"])
    await settle()
    #expect(sockets[0].sent.isEmpty)
    sockets[0].opened()
    #expect(sockets[0].requests.count == 1)
    sockets[0].receive(#"{"t":"reply","rid":1,"body":{"ok":true,"data":1}}"#)
    await settle()
    #expect(reply.result == .success(1))
  }

  @Test func aRequestWithNoReplyTimesOutAndDropsTheSocket() async {
    var sockets: [FakeSocket] = []
    var presences: [RelayPresence] = []
    let relay = connection { sockets.append($0) }
    relay.onPresence = { presences.append($0) }
    relay.start()
    sockets[0].opened()
    let reply = send(relay, ["op": "state"])
    await settle()
    clock.advance(15)
    await settle()
    #expect(reply.result == .failure(.offline))
    #expect(sockets[0].closed)
    #expect(presences.last == .offline)
    clock.advance(1)
    #expect(sockets.count == 2)
  }

  @Test func theComputerGoingOfflineFailsWhatIsWaiting() async {
    var sockets: [FakeSocket] = []
    var onlines = 0
    let relay = connection { sockets.append($0) }
    relay.onOnline = { onlines += 1 }
    relay.start()
    sockets[0].opened()
    sockets[0].receive(#"{"t":"presence","online":true,"version":"1.0.0"}"#)
    let reply = send(relay, ["op": "state"])
    await settle()
    sockets[0].receive(#"{"t":"presence","online":false,"version":null}"#)
    await settle()
    #expect(reply.result == .failure(.offline))
    sockets[0].receive(#"{"t":"presence","online":true,"version":"1.0.0"}"#)
    #expect(onlines == 2)
  }

  @Test func aRefusalIsReportedAndNotRetried() {
    var sockets: [FakeSocket] = []
    var presences: [RelayPresence] = []
    let relay = connection { sockets.append($0) }
    relay.onPresence = { presences.append($0) }
    relay.start()
    sockets[0].drop(code: 4429, reason: "subscription required")
    #expect(presences.last == RelayPresence(online: false, rejected: .subscription, reason: "subscription required"))
    clock.advance(60)
    #expect(sockets.count == 1)
    relay.resume()
    #expect(sockets.count == 1)
    relay.reconnect()
    #expect(sockets.count == 2)
  }

  @Test func dropsRetryWithADoublingDelay() {
    var sockets: [FakeSocket] = []
    let relay = connection { sockets.append($0) }
    relay.start()
    sockets[0].drop()
    #expect(clock.waiting == [1])
    clock.advance(1)
    sockets[1].drop()
    #expect(clock.waiting == [2])
    clock.advance(2)
    sockets[2].opened()
    sockets[2].drop()
    #expect(clock.waiting == [1])
  }

  @Test func aSilentConnectionIsDroppedWhenThePongNeverComes() {
    var sockets: [FakeSocket] = []
    var policy = RelayConnection.Policy()
    policy.random = { 0 }
    let relay = connection(policy: policy) { sockets.append($0) }
    relay.start()
    sockets[0].opened()
    clock.advance(30)
    #expect(sockets[0].sent == ["ping"])
    sockets[0].receive("pong")
    clock.advance(30)
    #expect(sockets[0].sent == ["ping", "ping"])
    clock.advance(10)
    #expect(sockets[0].closed)
  }

  @Test func closingFailsWhatIsWaitingAndStopsRetrying() async {
    var sockets: [FakeSocket] = []
    let relay = connection { sockets.append($0) }
    relay.start()
    let reply = send(relay, ["op": "state"])
    await settle()
    relay.close()
    await settle()
    #expect(reply.result == .failure(.offline))
    clock.advance(60)
    #expect(sockets.count == 1)
    await #expect(throws: RelayError.offline) { try await relay.request(["op": "meta"]) }
  }
}
