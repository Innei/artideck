import Foundation

public struct AskOption: Equatable, Sendable {
  public var value: String
  public var label: String
  public var hint: String?

  public init(value: String, label: String, hint: String? = nil) {
    self.value = value
    self.label = label
    self.hint = hint
  }
}

public struct DocumentAsk: Equatable, Sendable {
  public var id: String
  public var blockId: String
  public var recommend: String?
  public var placeholder: String?
  public var combine: [[String]]?
  public var max: Int?
  public var options: [AskOption]

  public init(id: String, blockId: String, recommend: String? = nil, placeholder: String? = nil, combine: [[String]]? = nil, max: Int? = nil, options: [AskOption]) {
    self.id = id
    self.blockId = blockId
    self.recommend = recommend
    self.placeholder = placeholder
    self.combine = combine
    self.max = max
    self.options = options
  }
}

public enum AskState: String, Sendable {
  case draft, submitted, settled, orphan
}

public struct AskView: Equatable, Sendable {
  public struct Other: Equatable, Sendable {
    public var name: String?
    public var choices: [String]
    public var text: String?
  }

  public var id: String
  public var blockId: String
  public var state: AskState
  public var recommend: String?
  public var placeholder: String?
  public var combine: [[String]]?
  public var max: Int?
  public var options: [AskOption]
  public var choice: String?
  public var choices: [String]
  public var recommended: [String]
  public var text: String?
  public var byRecommendation: Bool
  public var changed: Bool
  public var note: String?
  public var noteBy: String?
  public var stale: [String]?
  public var others: [Other]?

  public var isCombined: Bool { !(combine ?? []).isEmpty }
}

public struct AskSubmission: Equatable, Sendable {
  public var id: String
  public var at: String
  public var asks: [String]
  public var withdrawn: Bool
}

public enum Asks {
  static func picks(_ value: JSONValue?) -> [String] {
    switch value {
    case .string(let pick): [pick]
    case .array(let list): list.compactMap(\.string)
    default: []
    }
  }

  public static func choiceValue(_ picks: [String]) -> JSONValue {
    switch picks.count {
    case 0: .null
    case 1: .string(picks[0])
    default: .array(picks.map(JSONValue.string))
    }
  }

  public static func samePicks(_ a: [String], _ b: [String]) -> Bool {
    a.count == b.count && a.allSatisfy(b.contains)
  }

  private static func within(_ picks: [String], _ combine: [[String]]?) -> Bool {
    picks.count <= 1 || (combine ?? []).contains { set in picks.allSatisfy(set.contains) }
  }

  public static func nextPicks(_ picks: [String], _ value: String, combine: [[String]]?) -> [String] {
    if picks.contains(value) { return picks.filter { $0 != value } }
    let added = picks + [value]
    return within(added, combine) ? added : [value]
  }

  public static func picksFit(_ ask: DocumentAsk, _ picks: [String]) -> Bool {
    if let max = ask.max, picks.count > max { return false }
    let values = ask.options.map(\.value)
    return Set(picks).count == picks.count && picks.allSatisfy(values.contains) && within(picks, ask.combine)
  }

  public static func recommendedPicks(_ ask: DocumentAsk) -> [String] {
    guard let recommend = ask.recommend, !recommend.isEmpty else { return [] }
    guard !(ask.combine ?? []).isEmpty else { return [recommend] }
    return recommend.split(whereSeparator: \.isWhitespace).map(String.init)
  }

  public static func answerText(_ options: [AskOption], choices: [String], answer: String?) -> String {
    if let answer, !answer.isEmpty { return answer }
    let labels = choices.map { pick in options.first { $0.value == pick }?.label ?? pick }.joined(separator: " + ")
    return labels.isEmpty ? "—" : labels
  }

  private struct Entry {
    let thread: CommentThread
    let message: CommentMessage
  }

  private static func ordered(_ threads: [CommentThread], _ match: (JSONValue) -> Bool) -> [Entry] {
    threads.enumerated()
      .compactMap { index, thread -> (Int, Entry)? in
        guard let message = thread.messages.first(where: { !$0.deleted }), match(thread.anchor) else { return nil }
        return (index, Entry(thread: thread, message: message))
      }
      .sorted { a, b in a.1.message.at == b.1.message.at ? a.0 < b.0 : a.1.message.at < b.1.message.at }
      .map(\.1)
  }

  private static func submissions(_ threads: [CommentThread]) -> [AskSubmission] {
    let withdrawn = Set(ordered(threads) { $0["submit"]?.bool == false && $0["of"]?.string != nil }.compactMap { $0.thread.anchor["of"]?.string })
    return ordered(threads) { $0["submit"]?.bool == true }.map { entry in
      AskSubmission(
        id: entry.thread.id,
        at: entry.message.at,
        asks: (entry.thread.anchor["asks"]?.array ?? []).compactMap(\.string),
        withdrawn: withdrawn.contains(entry.thread.id)
      )
    }
  }

  public static func latestSubmission(_ threads: [CommentThread]) -> AskSubmission? {
    submissions(threads).last
  }

  public static func canWithdraw(_ threads: [CommentThread]) -> Bool {
    guard let latest = latestSubmission(threads), !latest.withdrawn else { return false }
    let noted = ordered(threads) { anchor in
      anchor["note"]?.bool == true && anchor["ask"]?.string.map(latest.asks.contains) == true
    }.contains { $0.message.at >= latest.at }
    return !noted
  }

  public static func draftIDs(_ asks: [DocumentAsk], threads: [CommentThread]) -> [String] {
    views(asks, threads: threads).filter { $0.state == .draft }.map(\.id)
  }

  private static func trimmed(_ value: JSONValue?) -> String? {
    guard let text = value?.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return text
  }

  public static func views(_ asks: [DocumentAsk], threads: [CommentThread]) -> [AskView] {
    let covered = Set(submissions(threads).filter { !$0.withdrawn }.flatMap(\.asks))
    var answers: [String: JSONValue] = [:]
    var remote: [String: [(anchor: JSONValue, name: String?)]] = [:]
    var remoteOrder: [String] = []
    for entry in ordered(threads, { $0["ask"]?.string != nil && $0["note"] == nil }) {
      let anchor = entry.thread.anchor
      let id = anchor["ask"]!.string!
      if anchor["remote"]?.bool == true {
        if remote[id] == nil { remoteOrder.append(id) }
        remote[id, default: []].append((anchor, entry.message.name))
      } else {
        answers[id] = anchor
      }
    }
    var agreed = Set<String>()
    for id in remoteOrder where answers[id] == nil {
      let list = remote[id]!
      let first = list[0].anchor
      let same = list.allSatisfy { item in
        samePicks(picks(item.anchor["choice"]), picks(first["choice"])) && item.anchor["answer"]?.string == first["answer"]?.string
      }
      if same {
        answers[id] = list.last!.anchor
        agreed.insert(id)
      }
    }
    var notes: [String: (text: String, by: String?)] = [:]
    for entry in ordered(threads, { $0["ask"]?.string != nil && $0["note"]?.bool == true }) {
      notes[entry.thread.anchor["ask"]!.string!] = (entry.message.text, entry.message.name)
    }

    let known = Set(asks.map(\.id))
    var seen = Set<String>()
    var orphanIDs: [String] = []
    for id in Array(answers.keys).sorted() + remoteOrder + Array(notes.keys).sorted() where !known.contains(id) && seen.insert(id).inserted {
      orphanIDs.append(id)
    }
    let orphans = orphanIDs.map { DocumentAsk(id: $0, blockId: "", options: []) }

    return (asks + orphans).map { ask in
      let answer = answers[ask.id]
      let note = notes[ask.id]
      let orphan = !known.contains(ask.id)
      let values = Set(ask.options.map(\.value))
      let raw = picks(answer?["choice"])
      var chosen = orphan ? raw : raw.filter(values.contains)
      var stale = raw.filter { !chosen.contains($0) }
      if !orphan, !chosen.isEmpty, !picksFit(ask, chosen) {
        chosen = []
        stale = raw
      }
      let text = trimmed(answer?["answer"])
      let answered = !chosen.isEmpty || text != nil
      let recommended = recommendedPicks(ask)
      let byRecommendation = !answered && !recommended.isEmpty
      let choices = answered ? chosen : recommended
      let state: AskState = orphan ? .orphan : note != nil ? .settled : covered.contains(ask.id) || agreed.contains(ask.id) ? .submitted : .draft
      let others = remote[ask.id]?.map { item in
        AskView.Other(name: item.name, choices: picks(item.anchor["choice"]), text: trimmed(item.anchor["answer"]))
      }
      return AskView(
        id: ask.id,
        blockId: ask.blockId,
        state: state,
        recommend: ask.recommend,
        placeholder: ask.placeholder,
        combine: ask.combine,
        max: ask.max,
        options: ask.options,
        choice: choices.first,
        choices: choices,
        recommended: recommended,
        text: text,
        byRecommendation: byRecommendation,
        changed: answered && (text != nil || !samePicks(chosen, recommended)),
        note: note?.text,
        noteBy: note?.by,
        stale: stale.isEmpty ? nil : stale,
        others: others
      )
    }
  }

  public static func isApproval(_ id: String) -> Bool {
    id.range(of: #"^approve(-\d+)?$"#, options: .regularExpression) != nil
  }

  public static func pendingApproval(_ views: [AskView]) -> AskView? {
    let drafts = views.filter { $0.state == .draft }
    let unanswered = { (view: AskView) in view.choice == nil && view.text == nil }
    guard let approval = drafts.first(where: { view in
      isApproval(view.id) && unanswered(view)
        && view.options.contains { $0.value == "approve" } && view.options.contains { $0.value == "revise" }
    }) else { return nil }
    return drafts.allSatisfy { $0.id == approval.id || !unanswered($0) } ? approval : nil
  }

  public static func ask(_ node: JSONValue, blockId: String) -> DocumentAsk? {
    guard let id = node["askId"]?.string else { return nil }
    let options = (node["options"]?.array ?? []).compactMap { option -> AskOption? in
      guard let value = option["value"]?.string else { return nil }
      let hint = option["hint"]?.string
      return AskOption(value: value, label: option["label"]?.string ?? value, hint: hint?.isEmpty == false ? hint : nil)
    }
    let combine = node["combine"]?.array?.map { ($0.array ?? []).compactMap(\.string) }
    return DocumentAsk(
      id: id,
      blockId: blockId,
      recommend: node["recommend"]?.string.flatMap { $0.isEmpty ? nil : $0 },
      placeholder: node["placeholder"]?.string.flatMap { $0.isEmpty ? nil : $0 },
      combine: combine?.isEmpty == false ? combine : nil,
      max: node["max"]?.number.map { Int($0) },
      options: options
    )
  }

  public static func inDocument(_ state: JSONValue) -> [DocumentAsk] {
    var found: [DocumentAsk] = []
    func visit(_ node: JSONValue, _ blockId: String) {
      if node["type"]?.string == "ask", let ask = ask(node, blockId: blockId) { found.append(ask) }
      for child in node["children"]?.array ?? [] { visit(child, blockId) }
    }
    for block in state["root"]?["children"]?.array ?? [] {
      visit(block, block["$"]?["blockId"]?.string ?? "")
    }
    return found
  }
}
