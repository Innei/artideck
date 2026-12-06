import ArtideckKit
import UIKit

final class ProjectFilterSheet: UITableViewController {
  private let projects: [ProjectCount]
  private let selected: ProjectFilter?
  private let choose: (ProjectFilter?) -> Void

  init(projects: [ProjectCount], selected: ProjectFilter?, choose: @escaping (ProjectFilter?) -> Void) {
    self.projects = projects
    self.selected = selected
    self.choose = choose
    super.init(style: .insetGrouped)
    title = String(localized: "dashboard.projects")
    modalPresentationStyle = .pageSheet
    sheetPresentationController?.detents = [.medium(), .large()]
    sheetPresentationController?.prefersGrabberVisible = true
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    tableView.register(UITableViewCell.self, forCellReuseIdentifier: "project")
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    projects.count + 1
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "project", for: indexPath)
    var content = UIListContentConfiguration.valueCell()
    let choice = indexPath.row == 0 ? nil : projects[indexPath.row - 1]
    switch choice?.project {
    case nil: content.text = String(localized: "dashboard.allProjects")
    case .named(let project):
      content.text = project
      content.textProperties.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
    case .unassigned: content.text = String(localized: "dashboard.unassigned")
    }
    content.secondaryText = choice.map { $0.count.formatted() } ?? projects.reduce(0) { $0 + $1.count }.formatted()
    cell.contentConfiguration = content
    cell.accessoryType = choice?.project == selected ? .checkmark : .none
    cell.accessibilityIdentifier = "project.\(indexPath.row)"
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    choose(indexPath.row == 0 ? nil : projects[indexPath.row - 1].project)
    dismiss(animated: true)
  }
}
