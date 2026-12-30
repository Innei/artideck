@testable import ArtideckKit
import Foundation
import Testing

struct ImageStoreTests {
  @Test func anImageSavedUnderOneGrantOpensUnderTheNextWithoutTheNetwork() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "image-store-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let transport = StubTransport([(200, Data([1, 2, 3]))])
    let store = ImageStore(folder: folder, transport: transport)
    let first = URL(string: "https://content.artideck.dev/ab12/7/3.owner.aaa/images/a.png")!
    let second = URL(string: "https://content.artideck.dev/ab12/7/9.owner.bbb/images/a.png")!
    #expect(await store.data(for: first) == Data([1, 2, 3]))
    #expect(await store.data(for: second) == Data([1, 2, 3]))
    #expect(transport.requests.count == 1)
  }

  @Test func aFailedFetchIsNotSaved() async {
    let folder = FileManager.default.temporaryDirectory.appending(path: "image-store-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let transport = StubTransport([(404, Data("nope".utf8)), (200, Data([7]))])
    let store = ImageStore(folder: folder, transport: transport)
    let url = URL(string: "https://content.artideck.dev/ab12/7/3.owner.aaa/images/a.png")!
    #expect(await store.data(for: url) == nil)
    #expect(await store.data(for: url) == Data([7]))
  }
}
