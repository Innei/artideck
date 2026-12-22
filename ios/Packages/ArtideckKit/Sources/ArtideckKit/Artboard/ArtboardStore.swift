import Foundation

@MainActor
public final class ArtboardStore {
  public private(set) var model: ArtboardModel
  public private(set) var canAct = false
  public private(set) var canRemove = false
  public private(set) var live = false
  public var onChange: (() -> Void)?

  public private(set) var payload: ArtboardPayload
  public private(set) var contentBase: String
  private var published: (payload: ArtboardPayload, contentBase: String)
  private let link: ArtifactLink
  private let client: CloudClient
  private let otherTitle: String
  private var threads: [CommentThread] = []
  private var stale: Set<String> = []
  private var liveSend: ((BoardOp) async throws -> BoardComments)?
  private var renewing = false

  public init(link: ArtifactLink, payload: ArtboardPayload, contentBase: String, client: CloudClient, page: String, otherTitle: String) {
    self.link = link
    self.payload = payload
    self.contentBase = contentBase
    self.client = client
    self.otherTitle = otherTitle
    published = (payload, contentBase)
    model = ArtboardModel(payload: payload, page: page, threads: [], stale: [], otherTitle: otherTitle)
  }

  public var page: String { model.page }

  public var openComments: Int {
    model.threads.filter { $0.isCommentThread && $0.isOpen && $0.hasLiveMessage }.count
  }

  public func load() async {
    guard !live, let page = try? await client.comments(link), !live else { return }
    canAct = page.canComment
    canRemove = page.canRemove
    replace(threads: page.threads, stale: [])
  }

  public func show(page: String) {
    model = ArtboardModel(payload: payload, page: page, threads: threads, stale: stale, otherTitle: otherTitle)
    onChange?()
  }

  public func goLive(payload: ArtboardPayload, contentBase: String, comments: BoardComments?, send: @escaping (BoardOp) async throws -> BoardComments) {
    live = true
    canAct = true
    canRemove = true
    liveSend = send
    if let comments {
      threads = comments.threads
      stale = comments.stale
    }
    adopt(payload: payload, contentBase: contentBase)
  }

  public func received(_ comments: BoardComments) {
    replace(threads: comments.threads, stale: comments.stale)
  }

  public func leaveLive() async {
    guard live else { return }
    live = false
    liveSend = nil
    canAct = false
    canRemove = false
    stale = []
    adopt(payload: published.payload, contentBase: published.contentBase)
    await load()
  }

  @discardableResult
  public func send(_ op: BoardOp) async -> Bool {
    let before = model
    model.apply(op, at: Date.now.formatted(.iso8601))
    onChange?()
    do {
      if let liveSend {
        received(try await liveSend(op))
      } else {
        try await client.send(op, on: link)
        if let page = try? await client.comments(link), !live { replace(threads: page.threads, stale: stale) }
      }
      return true
    } catch {
      model = before
      onChange?()
      return false
    }
  }

  @discardableResult
  public func renewIfExpiring(now: Date = .now) async -> Bool {
    guard !live, !renewing, let expiry = Self.grantExpiry(contentBase), expiry.timeIntervalSince(now) < 600 else { return false }
    renewing = true
    defer { renewing = false }
    guard let base = try? await client.artifact(link).contentBase?.absoluteString, !live else { return false }
    let next = base.hasSuffix("/") ? base : base + "/"
    guard next != contentBase else { return false }
    published.contentBase = next
    contentBase = next
    onChange?()
    return true
  }

  public static func grantExpiry(_ base: String) -> Date? {
    guard let match = base.firstMatch(of: /\/(\d{9,})\.[A-Za-z]+\.[^\/]+\/?$/), let seconds = Double(match.1) else { return nil }
    return Date(timeIntervalSince1970: seconds)
  }

  private func adopt(payload: ArtboardPayload, contentBase: String) {
    self.payload = payload
    self.contentBase = contentBase
    show(page: payload.canvas.pages.contains { $0.id == model.page } ? model.page : Self.firstPage(payload))
  }

  private func replace(threads: [CommentThread], stale: Set<String>) {
    self.threads = threads
    self.stale = stale
    model.replace(threads: threads, stale: stale)
    onChange?()
  }

  /// What the link names decides the page, then the agent's focus, which on a finished artboard is a
  /// verify group while the last design page is still the active one.
  public static func openingPage(_ payload: ArtboardPayload, target: [String: String]) -> String {
    let pages = payload.canvas.pages.map(\.id)
    let holding = { (id: String?) -> String? in
      guard let id else { return nil }
      return payload.canvas.boards[id]?.page ?? pages.first { page in
        let layout = payload.layout.pages[page]
        return layout?.groups[id] != nil || layout?.notes[id] != nil
      }
    }
    let wanted = [holding(target["board"]), holding(target["group"]), target["page"], holding(payload.canvas.focus)]
    return wanted.compactMap { $0 }.first(where: pages.contains) ?? firstPage(payload)
  }

  public static func firstPage(_ payload: ArtboardPayload) -> String {
    let pages = payload.canvas.pages.map(\.id)
    if let active = payload.canvas.activePage, pages.contains(active) { return active }
    return pages.first { page in payload.canvas.boards.values.contains { $0.page == page } } ?? pages.first ?? ""
  }
}
