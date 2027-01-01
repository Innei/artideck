import ArtideckKit
import UIKit

/// The owner's hub behind a verify report, reached through the relay: whether it is there to take every op,
/// and the threads it announces when they change.
@MainActor
final class VerifyLive {
  private final class Pause { var on = false }

  var onOnline: ((Bool) -> Void)?
  var onEvent: ((JSONValue) -> Void)?
  private(set) var online = false
  private let connection: RelayConnection
  private let pause = Pause()
  private var observers: [NSObjectProtocol] = []

  init(link: ArtifactLink, token: String) {
    var policy = RelayConnection.Policy()
    let pause = pause
    policy.paused = { pause.on }
    connection = RelayConnection(policy: policy) {
      URLSessionRelaySocket(request: Relay.viewerRequest(for: link, token: token))
    }
  }

  func start() {
    connection.onPresence = { [weak self] presence in
      guard let self, presence.online != online else { return }
      online = presence.online
      onOnline?(online)
    }
    connection.onEvent = { [weak self] in self?.onEvent?($0) }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.pause.on = true }
      },
      center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.pause.on = false
          self?.connection.resume()
        }
      },
    ]
    connection.start()
  }

  func request(_ body: JSONValue) async throws -> JSONValue {
    try await connection.request(body)
  }

  func stop() {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    connection.close()
  }
}
