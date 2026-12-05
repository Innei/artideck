@testable import ArtideckKit
import Foundation
import Testing

struct ArtboardCanvasTests {
  private func fixture() throws -> JSONValue {
    try JSONDecoder().decode(JSONValue.self, from: ArtideckKitTests.fixture("artboard.json"))
  }

  private func payload(_ json: JSONValue) throws -> ArtboardPayload {
    let raw = try #require(json["payload"])
    return try #require(ArtboardPayload(json: raw))
  }

  @Test func decodesThePayloadOfAPublishedArtboard() throws {
    let json = try fixture()
    let payload = try payload(json)
    #expect(payload.canvas.title == "Landing 赞助区改版")
    #expect(payload.canvas.pages.map(\.id) == ["r1", "r2"])
    #expect(payload.canvas.focus == "layout")
    #expect(payload.canvas.boards.count == 12)
    let wall = try #require(payload.canvas.boards["layout-b"])
    #expect(wall.rect == BoardRect(x: 1360, y: 300, w: 1280, h: 800))
    #expect(wall.kind == .html)
    #expect(payload.canvas.boards["actual"]?.kind == .image)
    #expect(payload.canvas.boards["clip"]?.kind == .video)
    #expect(payload.canvas.boards["card-b"]?.interactive == true)
    let cards = try #require(payload.canvas.groups["cards"])
    #expect(cards.boards == ["card-a", "card-b", "card-c"])
    #expect(cards.recommend == ["card-a", "card-c"])
    #expect(cards.combine == [["card-a", "card-c"]])
    #expect(payload.canvas.groups["layout"]?.recommend == ["layout-b"])
    #expect(payload.canvas.groups["verify-cold"]?.verify == true)
    #expect(payload.canvas.notes["r2-title"]?.kind == .title)
    #expect(payload.layout.pages["r2"]?.groups["cards"] == BoardRect(x: -48, y: 1256, w: 2176, h: 592))
    #expect(payload.layout.pages["r1"]?.bounds == CanvasBounds(minX: -48, minY: 0, maxX: 2688, maxY: 1148))
    #expect(payload.versions["pages/r2/layout.html"] == 1764900001234.5)
    #expect(payload.runtimeVersion == "1.126.0+r3")
    #expect(payload.pending == ["loose"])
  }

  @Test func buildsBoardAddressesTheWayTheWebDoes() throws {
    let json = try fixture()
    let payload = try payload(json)
    let base = try #require(json["contentBase"]?.string)
    for (key, expected) in [("sources", payload.runtimeVersion), ("bare", nil)] {
      for (id, web) in try #require(json[key]?.object) {
        let board = try #require(payload.canvas.boards[id])
        let address = BoardSource.address(contentBase: base, board: board, version: payload.versions[board.file] ?? 0, runtimeVersion: expected)
        let (path, props) = Self.split(address)
        let webAddress = try #require(web.string)
        let (webPath, webProps) = Self.split(webAddress)
        #expect(path == webPath, "\(id)")
        #expect(props == webProps, "\(id)")
      }
    }
  }

  @Test func loadsBoardsWhoseFileNameNeedsEscaping() throws {
    let json = try fixture()
    let payload = try payload(json)
    let board = try #require(payload.canvas.boards["card-a"])
    let url = try #require(BoardSource.url(contentBase: "https://content.artideck.dev/c/ab12/7/", board: board, version: 3, runtimeVersion: nil))
    #expect(url.absoluteString == "https://content.artideck.dev/c/ab12/7/pages/r2/card%20a.html?v=3")
  }

  @Test func rejectsAPayloadWithoutACanvas() throws {
    let json = try JSONDecoder().decode(JSONValue.self, from: Data(#"{"canvas":null,"layout":null,"versions":{}}"#.utf8))
    #expect(ArtboardPayload(json: json) == nil)
  }

  private static func split(_ address: String) -> (String, JSONValue?) {
    guard let hash = address.range(of: "#ryugi-props=") else { return (address, nil) }
    let encoded = String(address[hash.upperBound...])
    let text = encoded.removingPercentEncoding ?? ""
    return (String(address[..<hash.lowerBound]), try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)))
  }
}
