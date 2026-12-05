import ArtideckKit
import Foundation
import Testing

struct DocumentFormatTests {
  @Test func theAppSpeaksTheDocumentFormatTheWebAndHubShare() throws {
    let url = try #require(Bundle.module.url(forResource: "document-format", withExtension: "json", subdirectory: "Fixtures"))
    let data = try Data(contentsOf: url)
    let shared = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(shared["documentFormat"] as? Int == DocumentFormat.version)
  }

  @Test(arguments: [
    (1, "1.2.3", DocumentFormat.Editing.allowed),
    (2, "1.2.3", .updateApp),
    (0, "1.2.3", .updateComputer),
  ] as [(Int?, String?, DocumentFormat.Editing)])
  func editingNeedsTheSameFormatOnBothSides(format: Int?, version: String?, expected: DocumentFormat.Editing) {
    #expect(DocumentFormat.editing(hostFormat: format, hostVersion: version) == expected)
  }

  @Test func aHubThatReportsNoFormatIsAskedToUpdate() {
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: "1.2.3") == .updateComputer)
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: "1.125.3") == .updateComputer)
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: nil) == .updateComputer)
  }

  @Test func aHubFromBeforeFormatNumbersWithTheSameMinorVersionIsEditable() {
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: "1.126.0") == .allowed)
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: "1.126.7") == .allowed)
  }

  @Test func aDevelopmentHubIsAlwaysEditable() {
    #expect(DocumentFormat.editing(hostFormat: nil, hostVersion: "local-abc") == .allowed)
    #expect(DocumentFormat.editing(hostFormat: 9, hostVersion: "local-abc") == .allowed)
  }
}
