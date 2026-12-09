import UIKit

enum Catalog {
  static var available: Bool {
    #if DEBUG
    true
    #else
    Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    #endif
  }
}

final class CatalogViewController: UITableViewController {
  private struct Entry {
    let title: String
    let detail: String
    let symbol: String
    let identifier: String
    let make: () -> UIViewController
  }

  private let entries: [Entry] = [
    Entry(
      title: String(localized: "catalog.document"),
      detail: String(localized: "catalog.document.detail"),
      symbol: "doc.text",
      identifier: "catalog.document",
      make: { DocumentCatalogViewController() }
    ),
  ]

  init() {
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    navigationItem.title = String(localized: "catalog.title")
    tableView.accessibilityIdentifier = "catalog"
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    entries.count
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let entry = entries[indexPath.row]
    let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
    var content = UIListContentConfiguration.subtitleCell()
    content.text = entry.title
    content.secondaryText = entry.detail
    content.secondaryTextProperties.color = Palette.textSecondary
    content.image = UIImage(systemName: entry.symbol)
    cell.contentConfiguration = content
    cell.accessoryType = .disclosureIndicator
    cell.accessibilityIdentifier = entry.identifier
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    navigationController?.pushViewController(entries[indexPath.row].make(), animated: true)
  }
}
