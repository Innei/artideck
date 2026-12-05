import ArtideckDocument
import ArtideckKit
import Foundation
import UIKit

@MainActor
final class DocumentLive {
  typealias Status = LiveStatus

  var onStatus: ((Status) -> Void)?
  var onComments: ((CommentsPage) -> Void)?
  var onHubComments: ((Bool) -> Void)?
  private(set) var status = Status.connecting

  private let documentView: DocumentView
  private let contentBase: URL?
  private let transport: LiveDocument
  private var editing: LiveEditing?
  private var binding = false
  private var stopped = false
  private var presence: RelayPresence?
  private var syncing = true
  private var author: RevisionAuthor?
  private var touched = false
  private var hubComments = false
  private var observers: [NSObjectProtocol] = []

  init(link: ArtifactLink, token: String, contentBase: URL?, documentView: DocumentView) {
    self.documentView = documentView
    self.contentBase = contentBase
    transport = LiveDocument(link: link, token: token)
  }

  func start() {
    transport.connection.onPresence = { [weak self] in self?.presenceChanged($0) }
    transport.connection.onOnline = { [weak self] in self?.opened() }
    transport.onDocUpdate = { [weak self] in self?.editing?.sync.received($0) }
    transport.onComments = { [weak self] in self?.onComments?($0) }
    documentView.onBeginEditing = { [weak self] in self?.touch() }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.transport.paused = true }
      },
      center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.transport.paused = false
          self?.transport.connection.resume()
        }
      },
    ]
    transport.connection.start()
    refresh()
  }

  func stop() {
    stopped = true
    followComments()
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    documentView.setEditable(false)
    let leaving = editing
    let connection = transport.connection
    editing = nil
    Task {
      await leaving?.sync.close()
      leaving?.dispose()
      connection.close()
    }
  }

  private var format: DocumentFormat.Editing {
    DocumentFormat.editing(hostFormat: presence?.documentFormat, hostVersion: presence?.version)
  }

  func comment(_ body: JSONValue) async throws -> JSONValue {
    try await transport.comment(body)
  }

  private func presenceChanged(_ next: RelayPresence) {
    presence = next
    bindIfNeeded()
    followComments()
    refresh()
  }

  private func followComments() {
    let online = presence?.online == true && !stopped
    guard online != hubComments else { return }
    hubComments = online
    onHubComments?(online)
    guard online, format != .allowed else { return }
    Task { _ = try? await transport.state() }
  }

  private func opened() {
    if let editing { editing.sync.opened() } else { bindIfNeeded() }
  }

  private func bindIfNeeded() {
    guard !stopped, editing == nil, !binding, presence?.online == true, format == .allowed else { return }
    binding = true
    Task { await bind() }
  }

  private func bind() async {
    defer {
      binding = false
      refresh()
    }
    guard let state = try? await transport.state(), !stopped, editing == nil else { return }
    guard let live = try? LiveEditing(editor: documentView.editor, state: state, contentBase: contentBase, transport: transport) else { return }
    live.sync.onOffline = { [weak self] offline in
      self?.syncing = !offline
      self?.refresh()
    }
    live.sync.onLineageChanged = { [weak self] in self?.rebind() }
    live.onError = { [weak self] _ in self?.rebind() }
    editing = live
    syncing = true
    live.sync.start()
    if author == nil { author = await transport.author() }
    if touched { editing?.sign(author) }
  }

  private func rebind() {
    editing?.dispose()
    editing = nil
    bindIfNeeded()
    refresh()
  }

  private func touch() {
    touched = true
    editing?.sign(author)
  }

  func reconnect() {
    transport.connection.reconnect()
  }

  private func refresh() {
    let next = LiveStatus.of(presence: presence, format: format, bound: editing != nil, syncing: syncing)
    let editable = editing != nil && presence?.online == true && format == .allowed
    documentView.setEditable(editable && !stopped)
    guard next != status else { return }
    status = next
    onStatus?(next)
  }
}
