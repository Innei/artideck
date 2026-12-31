import Foundation

public struct CommentMessage: Equatable, Sendable, Decodable {
  public enum Author: String, Sendable, Decodable {
    case human, agent
  }

  public let id: String
  public let author: Author
  public let name: String?
  public let avatar: URL?
  public let text: String
  public let at: String
  public let deleted: Bool

  private enum Keys: String, CodingKey {
    case id, author, name, avatar, text, at, deleted
  }

  public init(id: String, author: Author, name: String? = nil, avatar: URL? = nil, text: String, at: String, deleted: Bool = false) {
    self.id = id
    self.author = author
    self.name = name
    self.avatar = avatar
    self.text = text
    self.at = at
    self.deleted = deleted
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    id = try container.decode(String.self, forKey: .id)
    author = (try? container.decode(Author.self, forKey: .author)) ?? .human
    name = try container.decodeIfPresent(String.self, forKey: .name)
    avatar = (try? container.decodeIfPresent(String.self, forKey: .avatar)).flatMap { $0.flatMap(URL.init(string:)) }
    text = (try? container.decode(String.self, forKey: .text)) ?? ""
    at = (try? container.decode(String.self, forKey: .at)) ?? ""
    deleted = (try? container.decode(Bool.self, forKey: .deleted)) ?? false
  }
}

public struct CommentThread: Equatable, Sendable, Decodable {
  public let id: String
  public let anchor: JSONValue
  public let status: String
  public let statusAt: String
  public let messages: [CommentMessage]

  public var blockId: String? { anchor["blockId"]?.string }
  public var quote: String { anchor["quote"]?.string ?? "" }
  public var ask: String? { anchor["ask"]?.string }
  public var resolved: Bool { status == "resolved" }
  public var isAskRecord: Bool { anchor["ask"] != nil || anchor["submit"] != nil }
  public var visibleMessages: [CommentMessage] { messages.filter { !$0.deleted } }
}

public struct CommentsPage: Equatable, Sendable, Decodable {
  public let threads: [CommentThread]
  public let signedIn: Bool
  public let canComment: Bool
  public let canRemove: Bool

  private enum Keys: String, CodingKey {
    case threads, signedIn, canComment, canRemove
  }

  public var comments: [CommentThread] { threads.filter { !$0.isAskRecord } }

  /// The threads of one page of a document with pages: those on a block the page holds, and those
  /// left on it (a thread without a page was left on the home page). The page is only a hint, so a
  /// block that moved takes its threads along.
  public func on(page: String, holds: (String) -> Bool) -> CommentsPage {
    let kept = threads.filter { thread in
      if let block = thread.blockId, holds(block) { return true }
      return (thread.anchor["page"]?.string ?? DocumentPages.home) == page
    }
    return CommentsPage(threads: kept, signedIn: signedIn, canComment: canComment, canRemove: canRemove)
  }

  public func thread(addedSince known: Set<String>, on blockId: String) -> CommentThread? {
    threads.last { !known.contains($0.id) && $0.blockId == blockId }
  }

  public init(threads: [CommentThread], signedIn: Bool, canComment: Bool, canRemove: Bool) {
    self.threads = threads
    self.signedIn = signedIn
    self.canComment = canComment
    self.canRemove = canRemove
  }

  /// The threads as the comments file the document page reads.
  public var file: JSONValue {
    .object(["version": 1, "threads": .array(threads.map { thread in
      .object([
        "id": .string(thread.id), "anchor": thread.anchor, "status": .string(thread.status), "statusAt": .string(thread.statusAt),
        "messages": .array(thread.messages.map { message in
          var fields: [String: JSONValue] = [
            "id": .string(message.id), "author": .string(message.author.rawValue), "text": .string(message.text), "at": .string(message.at),
          ]
          if let name = message.name { fields["name"] = .string(name) }
          if let avatar = message.avatar { fields["avatar"] = .string(avatar.absoluteString) }
          if message.deleted { fields["deleted"] = true }
          return .object(fields)
        }),
      ])
    })])
  }

  public static func live(_ file: JSONValue?) -> CommentsPage? {
    guard let threads = file?["threads"], let data = try? threads.data() else { return nil }
    guard let decoded = try? JSONDecoder().decode([CommentThread].self, from: data) else { return nil }
    return CommentsPage(threads: decoded, signedIn: true, canComment: true, canRemove: true)
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Keys.self)
    threads = (try? container.decode([CommentThread].self, forKey: .threads)) ?? []
    signedIn = (try? container.decode(Bool.self, forKey: .signedIn)) ?? false
    canComment = (try? container.decode(Bool.self, forKey: .canComment)) ?? false
    canRemove = (try? container.decode(Bool.self, forKey: .canRemove)) ?? false
  }
}

public enum CommentPost: Equatable, Sendable {
  case create(blockId: String, quote: String, text: String)
  /// A new thread on the anchor the document page gave: block ids, text ranges and all.
  case createAt(anchor: JSONValue, text: String)
  case reply(threadId: String, text: String)
  case answer(ask: String, choices: [String], answer: String?, text: String = "—")
  case submit
  case withdraw
  /// Marks a thread done, or opens it again; only the live hub takes these.
  case resolve(threadId: String)
  case reopen(threadId: String)

  public enum Route: Equatable, Sendable { case hub, cloud, refuse }

  public func route(live: Bool, openedLive: Bool) -> Route {
    if live { return .hub }
    if isLiveOnly { return .refuse }
    if openedLive, case .answer = self { return .refuse }
    return .cloud
  }

  public var isLiveOnly: Bool {
    switch self {
    case .submit, .withdraw, .resolve, .reopen: true
    default: false
    }
  }

  func body(onPage page: String?) -> JSONValue {
    switch self {
    case .create(let blockId, let quote, let text):
      var anchor: [String: JSONValue] = ["blockId": .string(blockId), "quote": .string(quote)]
      if let page, page != DocumentPages.home { anchor["page"] = .string(page) }
      return ["op": "create", "anchor": .object(anchor), "text": .string(text)]
    case .createAt(let given, let text):
      var anchor = given.object ?? [:]
      if let page, page != DocumentPages.home { anchor["page"] = .string(page) }
      return ["op": "create", "anchor": .object(anchor), "text": .string(text)]
    default:
      return body
    }
  }

  var body: JSONValue {
    switch self {
    case .create(let blockId, let quote, let text):
      ["op": "create", "anchor": ["blockId": .string(blockId), "quote": .string(quote)], "text": .string(text)]
    case .createAt(let anchor, let text):
      ["op": "create", "anchor": anchor, "text": .string(text)]
    case .reply(let threadId, let text):
      ["op": "reply", "threadId": .string(threadId), "text": .string(text)]
    case .answer(let ask, let choices, let answer, _):
      ["op": "answer", "ask": .string(ask), "choice": Self.choiceValue(choices), "answer": answer.map(JSONValue.string) ?? .null]
    case .submit, .withdraw, .resolve, .reopen:
      hubOp ?? .null
    }
  }

  /// The hub op for a post on `page`: a new thread there says which page it was on.
  public func hubOp(onPage page: String?) -> JSONValue? {
    guard let op = hubOp, op["op"]?.string == "create" else { return hubOp }
    return DocumentPages.relayRequest(op, page: page)
  }

  public var hubOp: JSONValue? {
    switch self {
    case .create(let blockId, let quote, let text):
      ["op": "create", "blockId": .string(blockId), "quote": .string(quote), "text": .string(text)]
    case .createAt(let anchor, let text):
      .object((anchor.object ?? [:]).filter { ["blockId", "blockIds", "textRanges", "diagram", "quote"].contains($0.key) }
        .merging(["op": "create", "text": .string(text)]) { $1 })
    case .reply(let threadId, let text):
      ["op": "reply", "threadId": .string(threadId), "text": .string(text)]
    case .answer(let ask, let choices, let answer, let text):
      [
        "op": "create", "blockId": "*", "quote": "", "ask": .string(ask), "choice": Self.choiceValue(choices),
        "answer": answer.map(JSONValue.string) ?? .null, "text": .string(text),
      ]
    case .submit:
      ["op": "create", "blockId": "*", "quote": "", "submit": true, "text": "Submitted the answers"]
    case .withdraw:
      ["op": "create", "blockId": "*", "quote": "", "submit": false, "text": "Withdrew the submit"]
    case .resolve(let threadId):
      ["op": "resolve", "threadId": .string(threadId)]
    case .reopen(let threadId):
      ["op": "reopen", "threadId": .string(threadId)]
    }
  }

  static func choiceValue(_ choices: [String]) -> JSONValue {
    switch choices.count {
    case 0: .null
    case 1: .string(choices[0])
    default: .array(choices.map(JSONValue.string))
    }
  }

  public static func hubDelete(threadId: String, messageId: String) -> JSONValue {
    ["op": "delete", "threadId": .string(threadId), "messageId": .string(messageId)]
  }
}

private struct PostedComment: Decodable {
  let id: String
}

extension CloudClient {
  public func comments(_ link: ArtifactLink) async throws(CloudError) -> CommentsPage {
    try await get(Self.commentsPath(link), query: Self.shareQuery(link))
  }

  @discardableResult
  public func postComment(_ post: CommentPost, on link: ArtifactLink) async throws(CloudError) -> String {
    let posted: PostedComment = try await send(
      request(Self.commentsPath(link), method: "POST", query: Self.shareQuery(link), body: try? post.body(onPage: link.page).data())
    )
    return posted.id
  }

  /// A comment body the document page wrote (an ask answer on a published copy), posted with the app's token.
  public func postCommentBody(_ body: Data, on link: ArtifactLink) async throws(CloudError) {
    _ = try await exchange(request(Self.commentsPath(link), method: "POST", query: Self.shareQuery(link), body: body))
  }

  public func removeComment(_ link: ArtifactLink, threadId: String, messageId: String) async throws(CloudError) {
    let path = "\(Self.commentsPath(link))/\(Self.segment(threadId))/\(Self.segment(messageId))"
    _ = try await exchange(request(path, method: "DELETE", query: Self.shareQuery(link)))
  }

  public func send(_ op: BoardOp, on link: ArtifactLink) async throws(CloudError) {
    switch op {
    case .delete(let threadId, let messageId):
      try await removeComment(link, threadId: threadId, messageId: messageId)
    case .create, .reply:
      _ = try await exchange(request(Self.commentsPath(link), method: "POST", query: Self.shareQuery(link), body: try? op.cloudBody?.data()))
    }
  }

  private static func commentsPath(_ link: ArtifactLink) -> String { "/api/a/\(segment(link.id))/comments" }

  private static func shareQuery(_ link: ArtifactLink) -> [URLQueryItem] {
    link.key.map { [URLQueryItem(name: "key", value: $0)] } ?? []
  }

  private static func segment(_ value: String) -> String {
    value.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? value
  }
}
