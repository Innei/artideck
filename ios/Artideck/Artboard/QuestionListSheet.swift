import ArtideckKit
import UIKit

@MainActor
enum ArtboardPages {
  static func menu(_ store: ArtboardStore, onPick: @escaping (String) -> Void) -> UIMenu {
    UIMenu(title: String(localized: "artboard.pages"), image: UIImage(systemName: "rectangle.stack"), children: store.payload.canvas.pages.map { page in
      UIAction(title: page.title, state: page.id == store.page ? .on : .off) { _ in onPick(page.id) }
    })
  }
}

extension CanvasPage {
  var title: String { name.isEmpty ? id : name }
}

final class QuestionListSheet: UITableViewController {
  private let store: ArtboardStore
  private let current: String?
  private let onPick: (String) -> Void
  private let onPage: (String) -> Void

  init(store: ArtboardStore, current: String?, onPick: @escaping (String) -> Void, onPage: @escaping (String) -> Void) {
    self.store = store
    self.current = current
    self.onPick = onPick
    self.onPage = onPage
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) { nil }

  static func present(from host: UIViewController, store: ArtboardStore, current: String?, onPick: @escaping (String) -> Void, onPage: @escaping (String) -> Void) {
    let navigation = UINavigationController(rootViewController: QuestionListSheet(store: store, current: current, onPick: onPick, onPage: onPage))
    if let presentation = navigation.sheetPresentationController {
      presentation.detents = [.medium(), .large()]
      presentation.prefersGrabberVisible = true
    }
    host.present(navigation, animated: true)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    navigationItem.title = String(localized: "artboard.questions")
    navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    let pages = store.payload.canvas.pages
    if let here = pages.first(where: { $0.id == store.page }), pages.count > 1 {
      let menu = ArtboardPages.menu(store) { [weak self] page in self?.dismiss(animated: true) { self?.onPage(page) } }
      var look = UIButton.Configuration.plain()
      look.title = here.title
      look.indicator = .popup
      look.baseForegroundColor = Palette.text
      let button = UIButton(configuration: look)
      button.menu = menu
      button.showsMenuAsPrimaryAction = true
      button.accessibilityIdentifier = "artboard.questions.pages"
      button.accessibilityLabel = String(localized: "artboard.pages")
      button.accessibilityValue = here.title
      navigationItem.leftBarButtonItem = UIBarButtonItem(customView: button)
    }
    tableView.register(UITableViewCell.self, forCellReuseIdentifier: "question")
    tableView.accessibilityIdentifier = "artboard.questions"
  }

  private var rounds: [PhoneRound] { store.model.rounds }

  override func numberOfSections(in tableView: UITableView) -> Int { rounds.count }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { rounds[section].title }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rounds[section].questions.count }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "question", for: indexPath)
    let question = rounds[indexPath.section].questions[indexPath.row]
    var content = UIListContentConfiguration.subtitleCell()
    content.text = question.title
    content.secondaryText = status(of: question)
    content.secondaryTextProperties.color = Palette.textSecondary
    cell.contentConfiguration = content
    cell.accessoryType = question.boards.contains(current ?? "") ? .checkmark : .none
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    let question = rounds[indexPath.section].questions[indexPath.row]
    let chosen = choice(of: question).flatMap { $0.byRecommendation ? nil : $0.choices.first }
    guard let board = chosen ?? question.boards.first else { return }
    dismiss(animated: true) { [onPick] in onPick(board) }
  }

  private func choice(of question: Question) -> GroupChoice? {
    guard let group = store.model.canvas.groups[question.id], group.choose, !group.verify else { return nil }
    return Choices.groupChoice(store.model.threads, group: question.id, recommend: group.recommend)
  }

  private func status(of question: Question) -> String? {
    let canvas = store.model.canvas
    if canvas.groups[question.id]?.verify == true {
      switch Verdicts.groupVerdict(store.model.threads, group: question.id, stale: store.model.stale).state {
      case .pass: return String(localized: "artboard.passed")
      case .reject: return String(localized: "artboard.rejected")
      case .pending: return String(localized: "artboard.status.pending")
      }
    }
    guard let found = choice(of: question) else { return nil }
    let names = found.choices.map { canvas.boards[$0]?.title ?? $0 }.joined(separator: " + ")
    if found.choice == nil { return String(localized: "artboard.status.unchosen") }
    return found.byRecommendation ? String(localized: "artboard.status.recommended \(names)") : String(localized: "artboard.status.chosen \(names)")
  }
}
