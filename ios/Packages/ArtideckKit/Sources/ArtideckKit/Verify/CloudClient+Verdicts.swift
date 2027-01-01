import Foundation

extension CloudClient {
  /// A verdict posted to Cloud while the owner's hub is away; Cloud hands it to the hub when it is back.
  public func postVerdict(_ op: VerifyOp, on link: ArtifactLink) async throws(CloudError) {
    guard case .verdict(let claim, let verdict, let text, let hash) = op else { return }
    let body: JSONValue = [
      "target": .string(claim),
      "verdict": .string(verdict.rawValue),
      "text": .string(text),
      "evidenceHash": hash.map(JSONValue.string) ?? .null,
    ]
    let id = link.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? link.id
    let query = link.key.map { [URLQueryItem(name: "key", value: $0)] } ?? []
    _ = try await exchange(request("/api/a/\(id)/verdicts", method: "POST", query: query, body: try? body.data()))
  }
}
