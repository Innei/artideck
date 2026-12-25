import UIKit
import WebKit

@MainActor
final class BoardWebViewPool {
  /// Grows to the boards on screen at once, such as a verify group shown on one page.
  var capacity: Int
  private let dataStore: WKWebsiteDataStore
  private var views: [BoardWebView] = []

  init(capacity: Int, dataStore: WKWebsiteDataStore) {
    self.capacity = capacity
    self.dataStore = dataStore
  }

  var live: [BoardWebView] { views }

  func view(for boardId: String, keeping visible: Set<String> = []) -> BoardWebView {
    if let index = views.firstIndex(where: { $0.boardId == boardId }) {
      let found = views.remove(at: index)
      views.append(found)
      return found
    }
    if views.count < capacity {
      let made = BoardWebView(dataStore: dataStore)
      views.append(made)
      return made
    }
    let index = views.firstIndex { !visible.contains($0.boardId ?? "") } ?? 0
    let reused = views.remove(at: index)
    reused.removeFromSuperview()
    reused.reset()
    views.append(reused)
    return reused
  }

  func existing(_ boardId: String) -> BoardWebView? {
    views.first { $0.boardId == boardId }
  }

  func drain() {
    for view in views {
      view.removeFromSuperview()
      view.reset()
    }
    views.removeAll()
  }
}
