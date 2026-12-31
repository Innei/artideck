import ArtideckKit
import Foundation
import Observation

@MainActor
@Observable
final class CommentsStore {
  enum Mode { case document, readOnly }

  let link: ArtifactLink
  let mode: Mode
  private(set) var page: CommentsPage?
  private(set) var failed = false
  /// A document with pages keeps only the threads of the page it shows; every thread arrives either way.
  @ObservationIgnored var onPage: ((CommentsPage) -> CommentsPage)? {
    didSet { refilter() }
  }
  @ObservationIgnored private var all: CommentsPage?
  @ObservationIgnored private let session: AppSession
  @ObservationIgnored private var hub: ((JSONValue) async throws -> JSONValue)?
  @ObservationIgnored private var openedLive = false

  init(link: ArtifactLink, mode: Mode, session: AppSession = .shared) {
    self.link = link
    self.mode = mode
    self.session = session
  }

  var openCount: Int {
    page?.comments.filter { !$0.resolved && !$0.visibleMessages.isEmpty }.count ?? 0
  }

  var canWrite: Bool { mode == .document && page?.canComment == true }

  var isLive: Bool { hub != nil }

  /// Threads are marked done (or opened again) only through the live hub; Cloud takes no such op.
  var canResolve: Bool { isLive && canWrite }

  func setResolved(_ resolved: Bool, threadId: String) async -> Bool {
    guard canResolve else { return false }
    return await post(resolved ? .resolve(threadId: threadId) : .reopen(threadId: threadId))
  }

  func goLive(_ send: @escaping (JSONValue) async throws -> JSONValue) {
    hub = send
    openedLive = true
  }

  func received(_ live: CommentsPage) {
    guard hub != nil else { return }
    show(live)
    failed = false
  }

  /// Picks the page's threads again, after the page's blocks changed.
  func refilter() {
    guard let all else { return }
    let next = onPage?(all) ?? all
    if next != page { page = next }
  }

  private func show(_ next: CommentsPage) {
    all = next
    page = onPage?(next) ?? next
  }

  func leaveLive() async {
    guard hub != nil else { return }
    hub = nil
    await load()
  }

  func load() async {
    if hub != nil { return }
    #if DEBUG
    if let path = ProcessInfo.processInfo.environment["ARTIDECK_COMMENTS_FIXTURE"], let data = FileManager.default.contents(atPath: path) {
      if let fixture = try? JSONDecoder().decode(CommentsPage.self, from: data) { show(fixture) }
      return
    }
    #endif
    do {
      let cloud = try await session.client.comments(link)
      guard hub == nil else { return }
      show(cloud)
      failed = false
    } catch {
      failed = page == nil
    }
  }

  func post(_ post: CommentPost) async -> Bool {
    guard canWrite else { return false }
    switch post.route(live: hub != nil, openedLive: openedLive) {
    case .hub:
      guard let hub, let op = post.hubOp(onPage: link.page) else { return false }
      return await sendLive(op, through: hub)
    case .refuse:
      return false
    case .cloud:
      break
    }
    do {
      try await session.client.postComment(post, on: link)
    } catch {
      return false
    }
    await load()
    return true
  }

  func remove(threadId: String, messageId: String) async -> Bool {
    guard page?.canRemove == true else { return false }
    if let hub { return await sendLive(CommentPost.hubDelete(threadId: threadId, messageId: messageId), through: hub) }
    do {
      try await session.client.removeComment(link, threadId: threadId, messageId: messageId)
    } catch {
      return false
    }
    await load()
    return true
  }

  private func sendLive(_ op: JSONValue, through hub: (JSONValue) async throws -> JSONValue) async -> Bool {
    guard let reply = try? await hub(["op": "comment", "comment": op]), let live = CommentsPage.live(reply["comments"]) else { return false }
    received(live)
    return true
  }
}
