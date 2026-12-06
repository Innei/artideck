import ArtideckKit
import UIKit

final class DashboardViewController: UIViewController {
  enum Section: Hashable { case waiting, recent }
  enum Item: Hashable { case waiting(String), row(String), link(ArtifactLink), skeleton(Int) }

  let store: LibraryStore
  private let session: AppSession
  private let open: (ArtifactLink, UIViewController) -> Void
  private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
  private var dataSource: UICollectionViewDiffableDataSource<Section, Item>!
  private var items: [String: ArtideckKit.LibraryItem] = [:]
  private var headers: [Section: (String, Int?)] = [:]
  private var appeared = false
  private let search = UISearchController(searchResultsController: nil)
  private lazy var filterItem = UIBarButtonItem(
    image: UIImage(systemName: "line.3.horizontal.decrease"),
    primaryAction: UIAction { [weak self] _ in self?.showProjects() }
  )

  init(session: AppSession = .shared, login: String, open: @escaping (ArtifactLink, UIViewController) -> Void) {
    self.session = session
    self.open = open
    store = LibraryStore(client: session.client, login: login, memory: DefaultsSpaceMemory())
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background
    title = String(localized: "dashboard.title")
    navigationItem.largeTitleDisplayMode = .always
    navigationItem.backButtonDisplayMode = .minimal
    collection.backgroundColor = Palette.background
    collection.delegate = self
    collection.keyboardDismissMode = .onDrag
    collection.refreshControl = UIRefreshControl(frame: .zero, primaryAction: UIAction { [weak self] _ in self?.reload() })
    collection.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(collection)
    NSLayoutConstraint.activate([
      collection.topAnchor.constraint(equalTo: view.topAnchor),
      collection.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      collection.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      collection.trailingAnchor.constraint(equalTo: view.trailingAnchor),
    ])
    configureDataSource()
    configureSearch()
    filterItem.accessibilityIdentifier = "library.filter"
    toolbarItems = [navigationItem.searchBarPlacementBarButtonItem, filterItem]
    store.onChange = { [weak self] in self?.render() }
    store.onSignedOut = { [weak self] in self?.session.forget() }
    NotificationCenter.default.addObserver(self, selector: #selector(foreground), name: UIApplication.willEnterForegroundNotification, object: nil)
    render()
    reload()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setToolbarHidden(false, animated: animated)
    if appeared { reload() }
    appeared = true
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    navigationController?.setToolbarHidden(true, animated: animated)
  }

  @objc private func foreground() {
    guard view.window != nil else { return }
    reload()
  }

  private func reload() {
    Task {
      await store.load()
      collection.refreshControl?.endRefreshing()
    }
  }

  private func configureSearch() {
    search.searchResultsUpdater = self
    search.obscuresBackgroundDuringPresentation = false
    search.searchBar.placeholder = String(localized: "dashboard.search")
    search.searchBar.autocapitalizationType = .none
    search.searchBar.autocorrectionType = .no
    search.searchBar.delegate = self
    search.searchBar.searchTextField.accessibilityIdentifier = "library.search"
    navigationItem.searchController = search
    navigationItem.hidesSearchBarWhenScrolling = false
    navigationItem.searchBarPlacementAllowsToolbarIntegration = true
  }

  private func configureDataSource() {
    let rows = UICollectionView.CellRegistration<LibraryRowCell, Item> { [weak self] cell, _, item in
      switch item {
      case .row(let id): if let entry = self?.items[id] { cell.show(entry) }
      case .link(let link): cell.show(link: link)
      default: break
      }
    }
    let cards = UICollectionView.CellRegistration<WaitingCardCell, String> { [weak self] cell, _, id in
      if let entry = self?.items[id] { cell.show(entry) }
    }
    let skeletons = UICollectionView.CellRegistration<SkeletonRowCell, Int> { _, _, _ in }
    dataSource = UICollectionViewDiffableDataSource(collectionView: collection) { collection, path, item in
      switch item {
      case .waiting(let id): collection.dequeueConfiguredReusableCell(using: cards, for: path, item: id)
      case .skeleton(let index): collection.dequeueConfiguredReusableCell(using: skeletons, for: path, item: index)
      case .row, .link: collection.dequeueConfiguredReusableCell(using: rows, for: path, item: item)
      }
    }
    let header = UICollectionView.SupplementaryRegistration<LibraryHeader>(elementKind: UICollectionView.elementKindSectionHeader) {
      [weak self] view, _, path in
      guard let self, let section = dataSource.sectionIdentifier(for: path.section), let (title, count) = headers[section] else { return }
      view.show(title: title, count: count)
    }
    dataSource.supplementaryViewProvider = { collection, _, path in
      collection.dequeueConfiguredReusableSupplementary(using: header, for: path)
    }
  }

  private func makeLayout() -> UICollectionViewCompositionalLayout {
    UICollectionViewCompositionalLayout { [weak self] index, _ in
      let section = self?.dataSource.sectionIdentifier(for: index) ?? .recent
      let layout: NSCollectionLayoutSection
      if section == .waiting {
        let size = NSCollectionLayoutSize(widthDimension: .absolute(214), heightDimension: .absolute(150))
        layout = NSCollectionLayoutSection(group: .horizontal(layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)]))
        layout.orthogonalScrollingBehavior = .continuous
        layout.interGroupSpacing = 10
        layout.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 20, bottom: 8, trailing: 20)
      } else {
        let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(LibraryRowCell.height))
        layout = NSCollectionLayoutSection(group: .vertical(layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)]))
        layout.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 24, trailing: 0)
      }
      if self?.headers[section] != nil {
        let header = NSCollectionLayoutBoundarySupplementaryItem(
          layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(40)),
          elementKind: UICollectionView.elementKindSectionHeader,
          alignment: .top
        )
        layout.boundarySupplementaryItems = [header]
      }
      return layout
    }
  }

  private func render() {
    navigationItem.leftBarButtonItem = DashboardMenus.spaceItem(store: store, login: session.account?.login)
    navigationItem.rightBarButtonItem = DashboardMenus.accountItem(session: session)
    filterItem.style = store.project == nil ? .plain : .prominent
    var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
    headers = [:]
    contentUnavailableConfiguration = nil
    switch store.state {
    case .loading:
      snapshot.appendSections([.recent])
      snapshot.appendItems((0..<6).map(Item.skeleton), toSection: .recent)
    case .failed(let error):
      contentUnavailableConfiguration = DashboardMenus.failure(error) { [weak self] in self?.reload() }
    case .loaded:
      guard let layout = store.layout else { break }
      items = Dictionary((layout.waiting + layout.recent).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
      if let link = layout.link {
        snapshot.appendSections([.recent])
        snapshot.appendItems([.link(link)], toSection: .recent)
        break
      }
      if !layout.waiting.isEmpty {
        headers[.waiting] = (String(localized: "dashboard.waiting"), layout.waiting.count)
        snapshot.appendSections([.waiting])
        snapshot.appendItems(layout.waiting.map { .waiting($0.id) }, toSection: .waiting)
      }
      if !layout.recent.isEmpty {
        if !layout.searching { headers[.recent] = (recentTitle(), nil) }
        snapshot.appendSections([.recent])
        snapshot.appendItems(layout.recent.map { .row($0.id) }, toSection: .recent)
      }
      if snapshot.numberOfItems == 0 {
        contentUnavailableConfiguration = layout.searching ? DashboardMenus.noResults(store.query) : DashboardMenus.empty()
      }
    }
    snapshot.reconfigureItems(snapshot.itemIdentifiers)
    dataSource.apply(snapshot, animatingDifferences: false)
    collection.collectionViewLayout.invalidateLayout()
  }

  private func recentTitle() -> String {
    switch store.project {
    case .named(let project): ArtifactKind.repository(project)
    case .unassigned: String(localized: "dashboard.unassigned")
    case nil: String(localized: "dashboard.recent")
    }
  }

  private func showProjects() {
    guard let layout = store.layout else { return }
    let sheet = ProjectFilterSheet(projects: layout.projects, selected: store.project) { [weak self] choice in
      self?.store.project = choice
    }
    present(sheet, animated: true)
  }

  private func entry(at path: IndexPath) -> (ArtifactLink, ArtideckKit.LibraryItem?)? {
    switch dataSource.itemIdentifier(for: path) {
    case .waiting(let id), .row(let id):
      guard let item = items[id], let link = item.link else { return nil }
      return (link, item)
    case .link(let link): return (link, nil)
    default: return nil
    }
  }
}

extension DashboardViewController: UICollectionViewDelegate {
  func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    collectionView.deselectItem(at: indexPath, animated: true)
    guard let (link, _) = entry(at: indexPath) else { return }
    open(link, self)
  }

  func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemsAt indexPaths: [IndexPath], point: CGPoint) -> UIContextMenuConfiguration? {
    guard let path = indexPaths.first, let (link, item) = entry(at: path), item != nil else { return nil }
    return UIContextMenuConfiguration(actionProvider: { [weak self] _ in
      DashboardMenus.itemMenu(link: link) { self?.share(link, from: path) }
    })
  }

  private func share(_ link: ArtifactLink, from path: IndexPath) {
    let sheet = UIActivityViewController(activityItems: [link.webURL], applicationActivities: nil)
    sheet.popoverPresentationController?.sourceView = collection.cellForItem(at: path)
    present(sheet, animated: true)
  }
}

extension DashboardViewController: UISearchResultsUpdating, UISearchBarDelegate {
  func updateSearchResults(for searchController: UISearchController) {
    let text = searchController.searchBar.text ?? ""
    if store.query != text { store.query = text }
  }

  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
    guard let link = store.layout?.link else { return }
    open(link, self)
  }
}
