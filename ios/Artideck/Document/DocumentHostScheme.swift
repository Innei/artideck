import ArtideckKit
import Foundation
import WebKit

/// Serves the document page from the bundled viewer folder, and its images through the disk cache,
/// fetching only from the content hosts the screen named.
final class DocumentHostScheme: NSObject, WKURLSchemeHandler {
  private static let folder = Bundle.main.url(forResource: "DocumentViewer", withExtension: nil)
  @MainActor var allowedHosts: Set<String> = []
  @MainActor private var running: Set<ObjectIdentifier> = []

  @MainActor
  func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
    let id = ObjectIdentifier(task)
    running.insert(id)
    guard let url = task.request.url else { return fail(task, 400) }
    if let path = DocumentAsset.bundlePath(for: url) {
      guard let file = Self.folder?.appending(path: path), let data = try? Data(contentsOf: file) else { return fail(task, 404) }
      return respond(task, data: data, type: DocumentAsset.mimeType(for: path))
    }
    guard let remote = DocumentAsset.remote(for: url, allowedHosts: allowedHosts) else { return fail(task, 403) }
    Task { @MainActor in
      let data = await ImageStore.shared.data(for: remote)
      guard running.contains(id) else { return }
      if let data { respond(task, data: data, type: DocumentAsset.mimeType(for: remote.lastPathComponent)) } else { fail(task, 404) }
    }
  }

  @MainActor
  func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
    running.remove(ObjectIdentifier(task))
  }

  @MainActor
  private func respond(_ task: any WKURLSchemeTask, data: Data, type: String) {
    guard running.remove(ObjectIdentifier(task)) != nil else { return }
    let response = HTTPURLResponse(
      url: task.request.url ?? DocumentAsset.page,
      statusCode: 200,
      httpVersion: "HTTP/1.1",
      headerFields: ["Content-Type": type, "Content-Length": String(data.count), "Access-Control-Allow-Origin": "*"]
    )!
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }

  @MainActor
  private func fail(_ task: any WKURLSchemeTask, _ status: Int) {
    guard running.remove(ObjectIdentifier(task)) != nil else { return }
    let response = HTTPURLResponse(url: task.request.url ?? DocumentAsset.page, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
    task.didReceive(response)
    task.didFinish()
  }
}
