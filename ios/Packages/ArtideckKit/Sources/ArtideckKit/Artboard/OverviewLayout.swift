public struct OverviewLayout: Equatable, Sendable {
  public struct Board: Equatable, Sendable {
    public var id: String
    public var rect: BoardRect
  }

  public struct Group: Equatable, Sendable {
    public var id: String
    public var title: String
    public var label: BoardRect
    public var frame: BoardRect
    public var boards: [Board]
  }

  public struct Section: Equatable, Sendable {
    public var id: String?
    public var title: String
    public var label: BoardRect
    public var groups: [Group]
  }

  public var sections: [Section]
  public var height: Double

  public init(sections: [Section], height: Double) {
    self.sections = sections
    self.height = height
  }

  static let margin = 14.0
  static let titleInset = 20.0
  static let titleHeight = 24.0
  static let labelInset = 22.0
  static let labelHeight = 16.0
  static let labelGap = 4.0
  static let padTop = 20.0
  static let padSide = 10.0
  static let padBottom = 22.0
  static let gap = 12.0
  static let columns = 3
  static let groupGap = 22.0
  static let roundGap = 40.0

  public static func make(_ rounds: [PhoneRound], sizes: [String: (Double, Double)], width: Double) -> OverviewLayout {
    let boardWidth = (width - margin * 2 - padSide * 2 - gap * Double(columns - 1)) / Double(columns)
    var y = 22.0
    var sections: [Section] = []
    for round in rounds {
      let title = BoardRect(x: titleInset, y: y, w: width - titleInset * 2, h: titleHeight)
      y += titleHeight + 18
      var groups: [Group] = []
      for (index, question) in round.questions.enumerated() {
        if index > 0 { y += groupGap }
        let label = BoardRect(x: labelInset, y: y, w: width - labelInset - margin, h: labelHeight)
        let top = y + labelHeight + labelGap
        var boards: [Board] = []
        var rowTop = top + padTop
        var widest = 0.0
        for row in stride(from: 0, to: question.boards.count, by: columns) {
          let ids = question.boards[row..<min(row + columns, question.boards.count)]
          var tallest = 0.0
          for (column, id) in ids.enumerated() {
            let size = sizes[id] ?? (1, 1)
            let height = size.0 > 0 ? boardWidth * size.1 / size.0 : boardWidth
            let x = margin + padSide + Double(column) * (boardWidth + gap)
            boards.append(Board(id: id, rect: BoardRect(x: x, y: rowTop, w: boardWidth, h: height)))
            tallest = max(tallest, height)
            widest = max(widest, x + boardWidth)
          }
          rowTop += tallest + gap
        }
        let bottom = (boards.isEmpty ? top + padTop : rowTop - gap) + padBottom
        let frame = BoardRect(x: margin, y: top, w: max(widest + padSide - margin, padSide * 2), h: bottom - top)
        groups.append(Group(id: question.id, title: question.title, label: BoardRect(x: label.x, y: label.y, w: label.w, h: label.h), frame: frame, boards: boards))
        y = bottom
      }
      sections.append(Section(id: round.id, title: round.title, label: title, groups: groups))
      y += roundGap
    }
    return OverviewLayout(sections: sections, height: y)
  }
}
