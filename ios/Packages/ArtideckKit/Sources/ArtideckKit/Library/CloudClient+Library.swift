import Foundation

extension CloudClient {
  public func library(space: String?) async throws(CloudError) -> [LibraryItem] {
    let page: LibraryPage = try await get("/api/account/artifacts", query: space.map { [URLQueryItem(name: "space", value: $0)] } ?? [])
    return page.artifacts
  }

  public func spaces() async throws(CloudError) -> [Space] {
    let page: SpacesPage = try await get("/api/account/spaces")
    return page.spaces
  }
}

private struct LibraryPage: Decodable {
  let artifacts: [LibraryItem]
}

private struct SpacesPage: Decodable {
  let spaces: [Space]
}
