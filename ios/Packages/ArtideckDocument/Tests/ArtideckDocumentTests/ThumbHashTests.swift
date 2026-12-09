@testable import ArtideckDocument
import Testing

struct ThumbHashTests {
  private func pixel(_ decoded: ThumbHash.Pixels, _ x: Int, _ y: Int) -> [UInt8] {
    let i = (y * decoded.width + x) * 4
    return Array(decoded.rgba[i..<i + 4])
  }

  @Test func decodesTheSamePixelsAsTheWeb() throws {
    let decoded = try #require(ThumbHash.pixels("3dgNVZhwd3eLh4eHiIiHiHiPBweH"))
    #expect(decoded.width == 32)
    #expect(decoded.height == 23)
    #expect(pixel(decoded, 0, 0) == [5,255,11,255])
    #expect(pixel(decoded, decoded.width / 2, decoded.height / 2) == [136,150,101,255])
    #expect(pixel(decoded, decoded.width - 1, decoded.height - 1) == [222,8,201,255])
  }

  @Test func rejectsWhatIsNotAHash() {
    #expect(ThumbHash.pixels("not base64!") == nil)
    #expect(ThumbHash.pixels("AAA=") == nil)
  }
}
