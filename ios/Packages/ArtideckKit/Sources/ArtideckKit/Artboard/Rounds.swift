import Foundation

public struct TitleRect: Equatable, Sendable {
  public var id: String
  public var text: String
  public var rect: BoardRect
}

public struct RoundInfo: Equatable, Sendable {
  public var id: String
  public var page: String
  public var title: String?
  public var groups: [String]
  public var closed: Bool
}

public struct Question: Equatable, Sendable {
  public var id: String
  public var title: String
  public var boards: [String]
  public var bounds: CanvasBounds
}

public struct PhoneRound: Equatable, Sendable {
  public var id: String?
  public var title: String
  public var questions: [Question]
}

public struct PagerPage: Equatable, Sendable {
  public var board: String
  public var option: Int
  public var options: Int
  public var question: String
  public var questionIndex: Int
  public var questionTitle: String
  public var questionTotal: Int
  public var round: String?
  /// The boards this page shows, top to bottom: the page's own board, or every board of a verify group.
  public var boards: [String] = []

  public init(board: String, option: Int, options: Int, question: String, questionIndex: Int, questionTitle: String, questionTotal: Int, round: String?, boards: [String]? = nil) {
    self.board = board
    self.option = option
    self.options = options
    self.question = question
    self.questionIndex = questionIndex
    self.questionTitle = questionTitle
    self.questionTotal = questionTotal
    self.round = round
    self.boards = boards ?? [board]
  }

  public func header(title: String) -> String {
    guard options > 1 else { return title }
    if title.wholeMatch(of: /[A-Z] · .*/) != nil { return title }
    return "\(Character(UnicodeScalar(UInt8(64 + min(option, 26))))) · " + title
  }
}

public enum ArtboardRounds {
  public static func pageTitles(_ canvas: CanvasSpec, _ layout: CanvasLayout, page: String) -> [TitleRect] {
    let rects = layout.pages[page]?.notes ?? [:]
    return canvas.notes
      .filter { $0.value.page == page && $0.value.kind == .title && rects[$0.key] != nil }
      .map { TitleRect(id: $0.key, text: $0.value.text, rect: rects[$0.key]!) }
      .sorted { $0.id < $1.id }
  }

  public static func titleAbove(_ titles: [TitleRect], minY: Double) -> TitleRect? {
    titles
      .filter { $0.rect.y + $0.rect.h <= minY }
      .sorted { $0.rect.y != $1.rect.y ? $0.rect.y > $1.rect.y : $0.id < $1.id }
      .first
  }

  public static func choiceRounds(_ canvas: CanvasSpec, _ layout: CanvasLayout) -> [RoundInfo] {
    var rounds: [RoundInfo] = []
    for page in canvas.pages {
      guard let pageLayout = layout.pages[page.id] else { continue }
      let titles = pageTitles(canvas, layout, page: page.id)
      let placed = canvas.groups.compactMap { id, group -> (id: String, group: GroupSpec, rect: BoardRect)? in
        guard let rect = pageLayout.groups[id], group.boards.contains(where: { canvas.boards[$0]?.page == page.id }) else { return nil }
        return (id, group, rect)
      }
      .sorted { ($0.rect.y, $0.rect.x, $0.id) < ($1.rect.y, $1.rect.x, $1.id) }
      var order: [String?] = []
      var entries: [String?: (title: TitleRect?, choices: [String])] = [:]
      for entry in placed {
        let title = titleAbove(titles, minY: entry.rect.y)
        let key = title?.id
        if entries[key] == nil {
          entries[key] = (title, [])
          order.append(key)
        }
        if entry.group.choose { entries[key]!.choices.append(entry.id) }
      }
      let titleY = { (title: TitleRect?) in title?.rect.y ?? -.infinity }
      let lowest = entries.values.map { titleY($0.title) }.max() ?? -.infinity
      let chosen = order
        .compactMap { key in entries[key].map { (key: key, entry: $0) } }
        .filter { !$0.entry.choices.isEmpty }
        .enumerated()
        .sorted { titleY($0.element.entry.title) != titleY($1.element.entry.title) ? titleY($0.element.entry.title) < titleY($1.element.entry.title) : $0.offset < $1.offset }
        .map(\.element)
      for (key, entry) in chosen {
        rounds.append(RoundInfo(
          id: key ?? "page:\(page.id)",
          page: page.id,
          title: entry.title?.text,
          groups: entry.choices,
          closed: titleY(entry.title) < lowest
        ))
      }
    }
    return rounds
  }

  public static func roundOfGroup(_ rounds: [RoundInfo], group: String) -> RoundInfo? {
    rounds.first { $0.groups.contains(group) }
  }

  public static func phoneRounds(_ canvas: CanvasSpec, _ layout: CanvasLayout, page: String, otherTitle: String) -> [PhoneRound] {
    guard let pageLayout = layout.pages[page] else { return [] }
    var grouped = Set<String>()
    var questions: [Question] = []
    for (id, group) in canvas.groups.sorted(by: { $0.key < $1.key }) {
      let boards = group.boards.filter { canvas.boards[$0]?.page == page }
      guard let rect = pageLayout.groups[id], !boards.isEmpty else { continue }
      grouped.formUnion(group.boards)
      questions.append(Question(id: id, title: group.title ?? id, boards: boards, bounds: rect.bounds))
    }
    for (id, board) in canvas.boards.sorted(by: { $0.key < $1.key }) where board.page == page && !grouped.contains(id) {
      questions.append(Question(id: id, title: board.title ?? id, boards: [id], bounds: board.rect.bounds))
    }
    questions.sort { ($0.bounds.minY, $0.bounds.minX, $0.id) < ($1.bounds.minY, $1.bounds.minX, $1.id) }

    let titles = pageTitles(canvas, layout, page: page)
    var order: [String?] = []
    var rounds: [String?: PhoneRound] = [:]
    for question in questions {
      let above = titleAbove(titles, minY: question.bounds.minY)
      let key = above?.id
      if rounds[key] == nil {
        rounds[key] = PhoneRound(id: key, title: above?.text ?? otherTitle, questions: [])
        order.append(key)
      }
      rounds[key]!.questions.append(question)
    }
    let titleY = { (id: String?) in titles.first { $0.id == id }?.rect.y ?? -.infinity }
    return order
      .enumerated()
      .sorted { titleY($0.element) != titleY($1.element) ? titleY($0.element) > titleY($1.element) : $0.offset < $1.offset }
      .compactMap { rounds[$0.element] }
  }

  public static func questionList(_ rounds: [PhoneRound]) -> [Question] {
    rounds.flatMap(\.questions)
  }

  public static func openingQuestion(_ rounds: [PhoneRound], target: String?) -> Question? {
    let list = questionList(rounds)
    if let target {
      if let found = rounds.first(where: { $0.id == target })?.questions.first
        ?? list.first(where: { $0.id == target })
        ?? list.first(where: { $0.boards.contains(target) })
      {
        return found
      }
    }
    return list.first
  }

  public static func stepQuestion(_ list: [Question], from current: String, by direction: Int) -> Question? {
    guard let index = list.firstIndex(where: { $0.id == current }) else { return nil }
    let next = index + direction
    return list.indices.contains(next) ? list[next] : nil
  }

  /// One page per board, except the questions in `stacked`, whose boards share a page.
  public static func pagerPages(_ round: PhoneRound, stacked: Set<String> = []) -> [PagerPage] {
    round.questions.enumerated().flatMap { index, question -> [PagerPage] in
      if stacked.contains(question.id), let first = question.boards.first {
        return [PagerPage(
          board: first, option: 1, options: 1, question: question.id, questionIndex: index + 1,
          questionTitle: question.title, questionTotal: round.questions.count, round: round.id, boards: question.boards
        )]
      }
      return question.boards.enumerated().map { option, board in
        PagerPage(
          board: board,
          option: option + 1,
          options: question.boards.count,
          question: question.id,
          questionIndex: index + 1,
          questionTitle: question.title,
          questionTotal: round.questions.count,
          round: round.id
        )
      }
    }
  }

  public static func pageOf(_ rounds: [PhoneRound], board: String) -> PagerPage? {
    for round in rounds {
      if let found = pagerPages(round).first(where: { $0.board == board }) { return found }
    }
    return nil
  }

  public static func startBoard(_ rounds: [PhoneRound], focus: String?) -> String? {
    openingQuestion(rounds, target: focus)?.boards.first
  }

  public static func questionStep(_ round: PhoneRound, from board: String, by direction: Int) -> String? {
    guard let at = round.questions.firstIndex(where: { $0.boards.contains(board) }) else { return nil }
    let next = at + direction
    return round.questions.indices.contains(next) ? round.questions[next].boards.first : nil
  }
}
