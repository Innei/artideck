import ArtideckKit
import Foundation
import UIKit

@MainActor
final class ArtboardLive {
  private final class Pause { var on = false }

  var onStatus: ((LiveStatus) -> Void)?
  var onLoad: ((ArtboardLoad) -> Void)?
  var onComments: ((BoardComments) -> Void)?
  var onOffline: (() -> Void)?
  private(set) var status = LiveStatus.connecting
  let feed: ArtboardFeed
  private let link: ArtifactLink
  private let pause = Pause()
  private var presence: RelayPresence?
  private var loaded = false
  private var liveBase: URL?
  private var observers: [NSObjectProtocol] = []

  init(link: ArtifactLink, token: String, liveContentBase: URL?) {
    self.link = link
    liveBase = liveContentBase
    var policy = RelayConnection.Policy()
    let pause = pause
    policy.paused = { pause.on }
    let connection = RelayConnection(policy: policy) {
      URLSessionRelaySocket(request: Relay.viewerRequest(for: link, token: token))
    }
    var renew: (() async -> String?)!
    feed = ArtboardFeed(connection: connection, liveContentBase: { await renew() })
    renew = { [weak self] in await self?.currentBase() }
  }

  func start() {
    feed.connection.onPresence = { [weak self] in self?.presenceChanged($0) }
    feed.onLoad = { [weak self] load in
      guard let self else { return }
      loaded = true
      onLoad?(load)
      refresh()
    }
    feed.onComments = { [weak self] in self?.onComments?($0) }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.pause.on = true }
      },
      center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.pause.on = false
          self?.feed.connection.resume()
        }
      },
    ]
    feed.start()
    refresh()
  }

  func stop() {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    feed.connection.close()
  }

  func reconnect() {
    feed.connection.reconnect()
  }

  func comment(_ op: BoardOp) async throws -> BoardComments {
    try await feed.comment(op)
  }

  private func presenceChanged(_ next: RelayPresence) {
    let wasOnline = presence?.online == true
    presence = next
    if wasOnline && !next.online {
      loaded = false
      onOffline?()
    }
    refresh()
  }

  private func refresh() {
    let next = LiveStatus.of(presence: presence, format: .allowed, bound: loaded, syncing: true)
    guard next != status else { return }
    status = next
    onStatus?(next)
  }

  private func currentBase() async -> String? {
    if let liveBase, (ArtboardStore.grantExpiry(liveBase.absoluteString) ?? .distantFuture).timeIntervalSinceNow > 3600 { return liveBase.absoluteString }
    if let renewed = try? await AppSession.shared.client.artifact(link).liveContentBase { liveBase = renewed }
    return liveBase?.absoluteString
  }}

extension ArtboardViewController {
  func startLive() {
    let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: moreMenu())
    guard artifact.liveContentBase != nil, let token = AppSession.shared.account?.token else {
      navigationItem.rightBarButtonItems = [more]
      return
    }
    let capsule = LiveCapsule(link: link)
    let live = ArtboardLive(link: link, token: token, liveContentBase: artifact.liveContentBase)
    live.onStatus = { status in capsule.show(status) }
    live.onLoad = { [weak self, weak live] load in
      guard let self, let live else { return }
      store.goLive(payload: load.payload, contentBase: load.contentBase, comments: load.comments) { [weak live] op in
        guard let live else { throw CancellationError() }
        return try await live.comment(op)
      }
      rebuild(focus: nil)
      navigationItem.rightBarButtonItems?.first?.menu = moreMenu()
    }
    live.onComments = { [weak self] comments in self?.store.received(comments) }
    live.onOffline = { [weak self] in
      guard let self else { return }
      Task {
        await self.store.leaveLive()
        self.rebuild(focus: nil)
        self.navigationItem.rightBarButtonItems?.first?.menu = self.moreMenu()
      }
    }
    capsule.onReconnect = { [weak live] in live?.reconnect() }
    navigationItem.rightBarButtonItems = [more, capsule.item]
    self.live = live
    live.start()
  }
}
