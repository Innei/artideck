import Foundation

/// A thread as the document page lists it: its id and the words it points at.
public struct HostThread: Equatable, Sendable {
  public let id: String
  public let label: String

  public init(id: String, label: String) {
    self.id = id
    self.label = label
  }
}

/// A heading the page reports for the outline menu; `id` is what `focus` takes back.
public struct DocumentHeading: Equatable, Sendable {
  public let id: String
  public let level: Int
  public let text: String

  public init(id: String, level: Int, text: String) {
    self.id = id
    self.level = level
    self.text = text
  }
}

/// Where the live document stands, as the page sees it over the relay.
public struct LiveHostStatus: Equatable, Sendable {
  public enum Block: String, Sendable {
    case updateApp = "update-app"
    case updateComputer = "update-computer"
  }

  public let online: Bool
  public let canEdit: Bool
  public let block: Block?
  public let hubVersion: String?
  public let machine: String?
  public let rejected: String?

  public init(online: Bool, canEdit: Bool, block: Block?, hubVersion: String?, machine: String? = nil, rejected: String? = nil) {
    self.online = online
    self.canEdit = canEdit
    self.block = block
    self.hubVersion = hubVersion
    self.machine = machine
    self.rejected = rejected
  }

  /// The same status the capsule showed when the app ran the relay itself.
  public var liveStatus: LiveStatus {
    guard online else { return rejected.flatMap(RelayPresence.Rejection.init(rawValue:)).map(LiveStatus.refused) ?? .offline }
    switch block {
    case .updateApp: return .readOnly(.updateApp)
    case .updateComputer: return .readOnly(.updateComputer)
    case nil: return .editing(machine: machine)
    }
  }
}

/// What the document page (the web viewer built into the app) sends the app.
public enum PageMessage: Equatable, Sendable {
  case ready
  case state(lineage: String, snapshot: String)
  case comments(JSONValue)
  case threads([HostThread])
  case comment(anchor: JSONValue)
  case openThread(String)
  case openList
  case openURL(URL)
  case outline([DocumentHeading])
  case liveStatus(LiveHostStatus)
  case needTicket(rid: Int)
  case fetch(rid: Int, path: String, method: String, body: String?)
  case reply(rid: Int, ok: Bool, data: JSONValue?, error: String?)
  /// The status pill above the title was tapped, at this rect of the page's viewport.
  case statusTap(CGRect)

  public init?(_ value: JSONValue) {
    let rid = value["rid"]?.number.map { Int($0) }
    switch value["type"]?.string {
    case "ready": self = .ready
    case "state":
      guard let lineage = value["lineage"]?.string, let snapshot = value["snapshot"]?.string else { return nil }
      self = .state(lineage: lineage, snapshot: snapshot)
    case "comments":
      guard let file = value["file"], file.object != nil else { return nil }
      self = .comments(file)
    case "threads":
      guard let list = value["threads"]?.array else { return nil }
      self = .threads(list.compactMap { item in
        guard let id = item["id"]?.string else { return nil }
        return HostThread(id: id, label: item["label"]?.string ?? "")
      })
    case "comment":
      guard let anchor = value["anchor"], anchor["blockId"]?.string != nil else { return nil }
      self = .comment(anchor: anchor)
    case "open-thread":
      guard let id = value["threadId"]?.string else { return nil }
      self = .openThread(id)
    case "open-list": self = .openList
    case "open-url":
      guard let text = value["url"]?.string, !text.isEmpty, let url = URL(string: text) else { return nil }
      self = .openURL(url)
    case "outline":
      guard let items = value["items"]?.array else { return nil }
      self = .outline(items.compactMap { item in
        guard let id = item["id"]?.string, let text = item["text"]?.string else { return nil }
        return DocumentHeading(id: id, level: Int(item["level"]?.number ?? 2), text: text)
      })
    case "live-status":
      self = .liveStatus(LiveHostStatus(
        online: value["online"]?.bool ?? false,
        canEdit: value["canEdit"]?.bool ?? false,
        block: value["block"]?.string.flatMap(LiveHostStatus.Block.init(rawValue:)),
        hubVersion: value["hubVersion"]?.string,
        machine: value["machine"]?.string,
        rejected: value["rejected"]?.string
      ))
    case "need-ticket":
      guard let rid else { return nil }
      self = .needTicket(rid: rid)
    case "fetch":
      guard let rid, let path = value["path"]?.string, let method = value["method"]?.string else { return nil }
      self = .fetch(rid: rid, path: path, method: method, body: value["body"]?.string)
    case "reply":
      guard let rid else { return nil }
      self = .reply(rid: rid, ok: value["ok"]?.bool ?? false, data: value["data"], error: value["error"]?.string)
    case "status-tap":
      let rect = value["rect"]
      guard let x = rect?["x"]?.number, let y = rect?["y"]?.number, let width = rect?["width"]?.number, let height = rect?["height"]?.number else {
        return nil
      }
      self = .statusTap(CGRect(x: x, y: y, width: width, height: height))
    default:
      return nil
    }
  }
}

/// What the app shows first: the published copy, or the live copy it kept from last time.
public struct HostView: Equatable, Sendable {
  public enum Content: Equatable, Sendable {
    case published(state: JSONValue)
    case kept(lineage: String, snapshot: String)
    /// Nothing published and nothing kept: the page shows the document once the hub answers.
    case waiting

    /// The live copy kept from last time when it is not older than what was published, else the published copy.
    public static func choose(live: Bool, saved: CachedLiveDocument?, publishedAt: Date?, state: JSONValue?) -> Content {
      if live, let saved, publishedAt.map({ saved.savedAt >= $0 }) ?? true {
        return .kept(lineage: saved.lineage, snapshot: saved.snapshot.base64EncodedString())
      }
      if let state { return .published(state: state) }
      if live, let saved { return .kept(lineage: saved.lineage, snapshot: saved.snapshot.base64EncodedString()) }
      return .waiting
    }

    /// Whether the sign-in notice takes the page's place: signed out, the live copy can never come, so a
    /// page with nothing to show would wait forever.
    public func asksForSignIn(signedIn: Bool) -> Bool { self == .waiting && !signedIn }

    /// Whether the "on your computer" notice takes the page's place: only when the page has nothing to show.
    /// A hub on another document format still shows the document, read-only.
    public func coversPage(_ status: LiveStatus) -> Bool {
      guard self == .waiting else { return false }
      switch status {
      case .offline, .refused: return true
      case .connecting, .editing, .readOnly: return false
      }
    }
  }

  /// The relay socket, without its ticket, and the content base of the live copy.
  public struct Live: Equatable, Sendable {
    public let url: URL
    public let contentBase: URL
    public init(url: URL, contentBase: URL) {
      self.url = url
      self.contentBase = contentBase
    }
  }

  /// A document with pages: its tree, and the site its page links point at.
  public struct Pages: Equatable, Sendable {
    public let origin: URL
    public let tree: JSONValue
    public init(origin: URL, tree: JSONValue) {
      self.origin = origin
      self.tree = tree
    }
  }

  public let id: String
  public let page: String?
  public let contentBase: URL
  public let content: Content
  public let comments: JSONValue?
  public let live: Live?
  public let pages: Pages?
  public let header: HostHeader?

  public init(
    id: String, page: String? = nil, contentBase: URL, content: Content, comments: JSONValue? = nil, live: Live? = nil, pages: Pages? = nil,
    header: HostHeader? = nil
  ) {
    self.id = id
    self.page = page
    self.contentBase = contentBase
    self.content = content
    self.comments = comments
    self.live = live
    self.pages = pages
    self.header = header
  }

  var json: JSONValue {
    var view: [String: JSONValue] = ["id": .string(id), "contentBase": .string(contentBase.absoluteString)]
    if let page { view["page"] = .string(page) }
    if let comments { view["comments"] = comments }
    if let live { view["live"] = ["url": .string(live.url.absoluteString), "contentBase": .string(live.contentBase.absoluteString)] }
    if let header { view["header"] = header.json }
    if let pages { view["pages"] = ["origin": .string(pages.origin.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))), "tree": pages.tree] }
    switch content {
    case .waiting:
      view["mode"] = "waiting"
    case .published(let state):
      view["mode"] = "published"
      view["state"] = state
    case .kept(let lineage, let snapshot):
      view["mode"] = "kept"
      view["lineage"] = .string(lineage)
      view["snapshot"] = .string(snapshot)
    }
    return .object(view)
  }
}

/// What the app sends the document page.
public enum NativeMessage: Sendable {
  case load(HostView)
  case reply(rid: Int, Result<JSONValue, ReplyError>)
  case comments(JSONValue)
  case commentOp(rid: Int, op: JSONValue)
  /// Scroll to a heading or block; with a thread, light that thread's mark and bring it to the top.
  case focus(blockId: String, threadId: String? = nil)
  /// The line above the title changed, as the live status moved.
  case header(HostHeader)
  /// Drop the relay socket and dial again, with a fresh ticket.
  case reconnect

  public struct ReplyError: Error, Equatable, Sendable, ExpressibleByStringLiteral {
    public let message: String
    public init(_ message: String) { self.message = message }
    public init(stringLiteral value: String) { message = value }
  }

  public var json: JSONValue {
    switch self {
    case .load(let view): ["type": "load", "view": view.json]
    case .reply(let rid, .success(let data)): ["type": "reply", "rid": .number(Double(rid)), "ok": true, "data": data]
    case .reply(let rid, .failure(let error)): ["type": "reply", "rid": .number(Double(rid)), "ok": false, "error": .string(error.message)]
    case .comments(let file): ["type": "comments", "file": file]
    case .commentOp(let rid, let op): ["type": "comment-op", "rid": .number(Double(rid)), "op": op]
    case .focus(let blockId, nil): ["type": "focus", "blockId": .string(blockId)]
    case .focus(let blockId, let threadId?): ["type": "focus", "blockId": .string(blockId), "threadId": .string(threadId)]
    case .header(let header): ["type": "header", "header": header.json]
    case .reconnect: ["type": "reconnect"]
    }
  }
}

/// The one Cloud request the page may have the app make with its token: posting this document's comments.
public enum DocumentFetch {
  public static func allowed(path: String, method: String, document: String) -> Bool {
    method == "POST" && path == "/api/a/\(document)/comments" && !document.contains("/") && !document.contains(".")
  }
}
