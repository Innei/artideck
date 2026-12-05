import ArtideckKit
import Foundation
import Synchronization

final class StubTransport: HTTPTransport {
  private let state: Mutex<(responses: [(Int, Data)], requests: [URLRequest])>

  init(_ responses: [(Int, Data)]) {
    state = Mutex((responses, []))
  }

  convenience init(status: Int, json: String) {
    self.init([(status, Data(json.utf8))])
  }

  var requests: [URLRequest] { state.withLock { $0.requests } }

  func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    let (status, body) = state.withLock { state in
      state.requests.append(request)
      return state.responses.isEmpty ? (500, Data()) : state.responses.removeFirst()
    }
    let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
    return (body, response)
  }
}

func fixture(_ name: String) throws -> Data {
  let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
  return try Data(contentsOf: url)
}
