import Foundation

private struct TicketBody: Decodable {
  let ticket: String
}

extension CloudClient {
  /// A short ticket the document page's relay socket carries instead of the app token.
  public func relayTicket(for id: String) async throws(CloudError) -> String {
    let path = "/api/relay/a/\(id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? id)/ticket"
    let body: TicketBody = try await send(request(path, method: "POST", body: Data("{}".utf8)))
    return body.ticket
  }
}
