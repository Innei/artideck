import Foundation

public struct BoardRect: Equatable, Hashable, Sendable {
  public var x: Double
  public var y: Double
  public var w: Double
  public var h: Double

  public init(x: Double, y: Double, w: Double, h: Double) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }

  init?(json: JSONValue?) {
    guard let x = json?["x"]?.number, let y = json?["y"]?.number, let w = json?["w"]?.number, let h = json?["h"]?.number else { return nil }
    self.init(x: x, y: y, w: w, h: h)
  }

  public var bounds: CanvasBounds { CanvasBounds(minX: x, minY: y, maxX: x + w, maxY: y + h) }
}

public struct CanvasBounds: Equatable, Hashable, Sendable {
  public var minX: Double
  public var minY: Double
  public var maxX: Double
  public var maxY: Double

  public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
    self.minX = minX
    self.minY = minY
    self.maxX = maxX
    self.maxY = maxY
  }

  init?(json: JSONValue?) {
    guard let minX = json?["minX"]?.number, let minY = json?["minY"]?.number,
      let maxX = json?["maxX"]?.number, let maxY = json?["maxY"]?.number
    else { return nil }
    self.init(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
  }
}

public struct BoardSpec: Equatable, Sendable {
  public enum Kind: String, Sendable { case html, image, video }

  public var kind: Kind
  public var file: String
  public var page: String
  public var rect: BoardRect
  public var title: String?
  public var interactive: Bool
  public var props: JSONValue?

  init?(json: JSONValue) {
    let kind = json["type"]?.string.flatMap(Kind.init(rawValue:)) ?? .html
    let file = kind == .html ? json["file"]?.string : (json["file"]?.string ?? json["src"]?.string)
    guard let file, let page = json["page"]?.string else { return nil }
    self.kind = kind
    self.file = file
    self.page = page
    rect = BoardRect(json: json) ?? BoardRect(x: json["x"]?.number ?? 0, y: json["y"]?.number ?? 0, w: json["w"]?.number ?? 0, h: json["h"]?.number ?? 0)
    title = json["title"]?.string
    interactive = json["interactive"]?.bool == true
    props = json["props"]
  }

  public var isMedia: Bool { kind != .html }
}

public struct GroupSpec: Equatable, Sendable {
  public var title: String?
  public var boards: [String]
  public var choose: Bool
  public var verify: Bool
  public var recommend: [String]
  public var combine: [[String]]
  public var from: String?
  public var capturedAt: String?

  init?(json: JSONValue) {
    guard let boards = json["boards"]?.array?.compactMap(\.string) else { return nil }
    self.boards = boards
    title = json["title"]?.string
    choose = json["choose"]?.bool == true
    verify = json["verify"]?.bool == true
    if let one = json["recommend"]?.string {
      recommend = [one]
    } else {
      recommend = json["recommend"]?.array?.compactMap(\.string) ?? []
    }
    combine = json["combine"]?.array?.map { $0.array?.compactMap(\.string) ?? [] } ?? []
    from = json["from"]?.string
    capturedAt = json["capturedAt"]?.string
  }
}

public struct NoteSpec: Equatable, Sendable {
  public enum Kind: String, Sendable { case title, sticky, condition }

  public var kind: Kind
  public var page: String
  public var text: String
  public var description: String?
  public var x: Double?
  public var y: Double?

  init?(json: JSONValue) {
    guard let kind = json["kind"]?.string.flatMap(Kind.init(rawValue:)), let page = json["page"]?.string, let text = json["text"]?.string else { return nil }
    self.kind = kind
    self.page = page
    self.text = text
    description = json["description"]?.string
    x = json["x"]?.number
    y = json["y"]?.number
  }
}

public struct EdgeSpec: Equatable, Sendable {
  public var from: String
  public var to: String
  public var label: String?

  public init(from: String, to: String, label: String? = nil) {
    self.from = from
    self.to = to
    self.label = label
  }

  init?(json: JSONValue) {
    guard let from = json["from"]?.string, let to = json["to"]?.string else { return nil }
    self.init(from: from, to: to, label: json["label"]?.string.flatMap { $0.isEmpty ? nil : $0 })
  }
}

public struct CanvasPage: Equatable, Sendable {
  public var id: String
  public var name: String
}

public struct CanvasSpec: Equatable, Sendable {
  public var title: String?
  public var activePage: String?
  public var focus: String?
  public var pages: [CanvasPage]
  public var boards: [String: BoardSpec]
  public var groups: [String: GroupSpec]
  public var notes: [String: NoteSpec]
  public var edges: [String: EdgeSpec]

  init?(json: JSONValue) {
    guard let pages = json["pages"]?.array, let boards = json["boards"]?.object else { return nil }
    self.pages = pages.compactMap { page in
      guard let id = page["id"]?.string else { return nil }
      return CanvasPage(id: id, name: page["name"]?.string ?? id)
    }
    self.boards = boards.compactMapValues(BoardSpec.init(json:))
    groups = (json["groups"]?.object ?? [:]).compactMapValues(GroupSpec.init(json:))
    notes = (json["notes"]?.object ?? [:]).compactMapValues(NoteSpec.init(json:))
    edges = (json["edges"]?.object ?? [:]).compactMapValues(EdgeSpec.init(json:))
    title = json["title"]?.string
    activePage = json["activePage"]?.string
    focus = json["focus"]?["target"]?.string
  }
}

public struct PageLayout: Equatable, Sendable {
  public var bounds: CanvasBounds?
  public var groups: [String: BoardRect]
  public var notes: [String: BoardRect]

  init(json: JSONValue) {
    bounds = CanvasBounds(json: json["bounds"])
    groups = (json["groups"]?.object ?? [:]).compactMapValues { BoardRect(json: $0) }
    notes = (json["notes"]?.object ?? [:]).compactMapValues { BoardRect(json: $0) }
  }
}

public struct CanvasLayout: Equatable, Sendable {
  public var pages: [String: PageLayout]

  init(json: JSONValue?) {
    pages = (json?["pages"]?.object ?? [:]).mapValues(PageLayout.init(json:))
  }
}

public struct ArtboardPayload: Equatable, Sendable {
  public var canvas: CanvasSpec
  public var layout: CanvasLayout
  public var versions: [String: Double]
  public var runtimeVersion: String?
  public var pending: [String]

  public init?(json: JSONValue) {
    guard let canvasJSON = json["canvas"], let canvas = CanvasSpec(json: canvasJSON) else { return nil }
    self.canvas = canvas
    layout = CanvasLayout(json: json["layout"])
    versions = (json["versions"]?.object ?? [:]).compactMapValues(\.number)
    runtimeVersion = json["runtimeVersion"]?.string
    pending = json["pending"]?.array?.compactMap(\.string) ?? []
  }
}
