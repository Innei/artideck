import Foundation

@MainActor
public final class RelayConnection {
  public struct Policy {
    public var heartbeat: Double = 30
    public var pongTimeout: Double = 10
    public var maxAttempts = 8
    public var stable: Double = 30
    public var random: () -> Double = { Double.random(in: 0..<1) }
    public var paused: () -> Bool = { false }

    public init() {}
  }

  public var onPresence: ((RelayPresence) -> Void)?
  public var onEvent: ((JSONValue) -> Void)?
  public var onOnline: (() -> Void)?

  private let makeSocket: () -> RelaySocket
  private let scheduler: RelayScheduler
  private let now: () -> Double
  private let policy: Policy?
  private let baseRetry: Double
  private let maxRetry: Double
  private let timeout: Double

  private var pending: [Int: (resume: (Result<JSONValue, RelayError>) -> Void, timer: RelayTimer)] = [:]
  private var queue: [(rid: Int, text: String)] = []
  private var socket: RelaySocket?
  private var openedAt: Double?
  private var open = false
  private var online = false
  private var nextRid = 1
  private var delay: Double
  private var retry: RelayTimer?
  private var closed = false
  private var failures = 0
  private var refused = false
  private var heartbeat: RelayTimer?
  private var pongDeadline: RelayTimer?

  public init(
    policy: Policy? = Policy(),
    retry: Double = 1,
    maxRetry: Double = 30,
    timeout: Double = 15,
    scheduler: RelayScheduler = ClockScheduler(),
    now: @escaping () -> Double = { Date().timeIntervalSince1970 },
    socket: @escaping () -> RelaySocket
  ) {
    self.policy = policy
    self.baseRetry = retry
    self.maxRetry = maxRetry
    self.timeout = timeout
    self.delay = retry
    self.scheduler = scheduler
    self.now = now
    self.makeSocket = socket
  }

  public func start() {
    connect()
  }

  public func request(_ body: JSONValue) async throws(RelayError) -> JSONValue {
    if closed { throw .offline }
    let rid = nextRid
    nextRid += 1
    let text = RelayFrame.request(rid: rid, body: body)
    let result = await withCheckedContinuation { (continuation: CheckedContinuation<Result<JSONValue, RelayError>, Never>) in
      let timer = scheduler.after(timeout) { [weak self] in
        guard let self else { return }
        self.settle(rid, .failure(.offline))
        if let socket = self.socket { self.disconnect(socket, code: nil, reason: "") }
      }
      pending[rid] = ({ continuation.resume(returning: $0) }, timer)
      if open, let socket { socket.send(text) } else { queue.append((rid, text)) }
    }
    return try result.get()
  }

  public func resume() {
    if !refused { restart() }
  }

  public func reconnect() {
    refused = false
    restart()
  }

  public func close() {
    closed = true
    retry?.cancel()
    if let socket { disconnect(socket, code: nil, reason: "") }
    queue.removeAll()
    failPending()
  }

  private func connect() {
    guard !closed else { return }
    let current = makeSocket()
    socket = current
    openedAt = nil
    current.onOpen = { [weak self, weak current] in
      guard let self, let current, !self.closed, self.socket === current else { return }
      self.open = true
      self.openedAt = self.now()
      self.delay = self.baseRetry
      self.startHeartbeat(current)
      let queued = self.queue
      self.queue.removeAll()
      for item in queued { current.send(item.text) }
    }
    current.onMessage = { [weak self, weak current] text in
      guard let self, let current, !self.closed, self.socket === current else { return }
      if text == RelayFrame.pong {
        self.pongDeadline?.cancel()
        self.pongDeadline = nil
        return
      }
      if let update = RelayUpdate.decode(text) { self.receive(update) }
    }
    current.onClose = { [weak self, weak current] code, reason in
      guard let self, let current else { return }
      self.disconnect(current, code: code, reason: reason)
    }
  }

  private func receive(_ update: RelayUpdate) {
    switch update {
    case .presence(let presence):
      let wasOnline = online
      online = presence.online
      if !online { failPending() }
      onPresence?(presence)
      if online && !wasOnline { onOnline?() }
    case .reply(let rid, let result):
      settle(rid, result)
    case .event(let body):
      onEvent?(body)
    }
  }

  private func settle(_ rid: Int, _ result: Result<JSONValue, RelayError>) {
    guard let waiter = pending.removeValue(forKey: rid) else { return }
    queue.removeAll { $0.rid == rid }
    waiter.timer.cancel()
    waiter.resume(result)
  }

  private func failPending() {
    for rid in pending.keys.sorted() { settle(rid, .failure(.offline)) }
  }

  private func disconnect(_ current: RelaySocket, code: Int?, reason: String) {
    guard socket === current else { return }
    stopHeartbeat()
    open = false
    socket = nil
    queue.removeAll()
    failPending()
    online = false
    let rejected = code == Relay.rejectedCode
    onPresence?(rejected ? RelayPresence(online: false, rejected: RelayPresence.rejection(for: reason), reason: reason) : .offline)
    refused = rejected
    if !closed && !rejected { scheduleRetry(alive: openedAt.map { now() - $0 }) }
    current.onClose = nil
    current.close()
  }

  private func scheduleRetry(alive: Double?) {
    guard let policy else {
      retry = scheduler.after(delay) { [weak self] in self?.connect() }
      delay = min(delay * 2, maxRetry)
      return
    }
    failures = alive.map { $0 >= policy.stable } == true ? 0 : failures + 1
    if policy.paused() || failures >= policy.maxAttempts { return }
    retry = scheduler.after(delay + policy.random() * delay) { [weak self] in self?.connect() }
    delay = min(delay * 2, maxRetry)
  }

  private func restart() {
    guard !closed, socket == nil else { return }
    retry?.cancel()
    delay = baseRetry
    failures = 0
    connect()
  }

  private func startHeartbeat(_ current: RelaySocket) {
    guard let policy else { return }
    heartbeat = scheduler.after(policy.heartbeat) { [weak self, weak current] in
      guard let self, let current, self.socket === current else { return }
      if !policy.paused() {
        current.send(RelayFrame.ping)
        if self.pongDeadline == nil {
          self.pongDeadline = self.scheduler.after(policy.pongTimeout) { [weak self, weak current] in
            guard let self, let current else { return }
            self.disconnect(current, code: nil, reason: "")
          }
        }
      }
      self.startHeartbeat(current)
    }
  }

  private func stopHeartbeat() {
    heartbeat?.cancel()
    pongDeadline?.cancel()
    heartbeat = nil
    pongDeadline = nil
  }
}

public enum Relay {
  static let rejectedCode = 4429

  /// The viewer socket's address with no credentials, for the document page to add its ticket to.
  public static func viewerURL(for link: ArtifactLink, origin: URL = Cloud.origin) -> URL {
    var parts = URLComponents(url: origin, resolvingAgainstBaseURL: false)!
    parts.scheme = parts.scheme == "http" ? "ws" : "wss"
    parts.percentEncodedPath = "/api/relay/a/\(link.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? link.id)"
    parts.queryItems = [URLQueryItem(name: "reject", value: "close")]
    return parts.url!
  }

  public static func viewerRequest(for link: ArtifactLink, origin: URL = Cloud.origin, token: String) -> URLRequest {
    var parts = URLComponents(url: origin, resolvingAgainstBaseURL: false)!
    parts.scheme = parts.scheme == "http" ? "ws" : "wss"
    parts.percentEncodedPath = "/api/relay/a/\(link.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? link.id)"
    parts.queryItems = [URLQueryItem(name: "reject", value: "close")]
    var request = URLRequest(url: parts.url!)
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    return request
  }
}
