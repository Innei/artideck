import ArtideckDocument
import ArtideckKit
import UIKit

final class DocumentCatalogViewController: UIViewController {
  private let documentView = DocumentView()

  override func loadView() {
    view = documentView
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    navigationItem.title = String(localized: "catalog.document")
    navigationItem.largeTitleDisplayMode = .never
    let base = DocumentCatalog.contentBase
    documentView.blockPage = BlockPage(
      url: Cloud.origin.appending(path: "a/node-catalog/block"),
      artifactID: "node-catalog",
      contentBase: base,
      dataStore: WebSessions.shared.dataStore
    )
    documentView.setHeader(DocumentHeader(symbol: "doc.text", kind: String(localized: "kind.document"), meta: String(localized: "catalog.title")))
    if let state = try? DocumentCatalog.state() {
      try? documentView.load(state, contentBase: base)
      documentView.showRefs(DocumentCatalog.refs)
      documentView.showComments(DocumentCatalog.comments)
    }
    let jump = UIBarButtonItem(image: UIImage(systemName: "list.bullet"), menu: outlineMenu())
    jump.accessibilityLabel = String(localized: "catalog.outline")
    jump.accessibilityIdentifier = "catalog.outline"
    navigationItem.rightBarButtonItem = jump
  }

  private func outlineMenu() -> UIMenu {
    UIMenu(children: documentView.outline().filter { $0.level == 2 }.map { item in
      UIAction(title: item.title) { [weak self] _ in self?.documentView.scroll(to: item) }
    })
  }
}
