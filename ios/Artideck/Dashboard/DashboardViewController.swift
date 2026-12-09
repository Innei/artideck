import ArtideckKit
import UIKit

final class DashboardViewController: UIViewController {
  enum Section: Hashable { case recent }
  enum Item: Hashable { case row(String), link(ArtifactLink), skeleton(Int) }

  let store: LibraryStore
  private let session: AppSession
  private let open: (ArtifactLink, UIViewController) -> Void
  private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
  private var dataSource: UICollectionViewDiffableDataSource<Section, Item>!
  private var items: [String: ArtideckKit.LibraryItem] = [:]
  private var header: String?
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
    store.typeName = ArtifactKind.name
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
    let skeletons = UICollectionView.CellRegistration<SkeletonRowCell, Int> { _, _, _ in }
    dataSource = UICollectionViewDiffableDataSource(collectionView: collection) { collection, path, item in
      switch item {
      case .skeleton(let index): collection.dequeueConfiguredReusableCell(using: skeletons, for: path, item: index)
      case .row, .link: collection.dequeueConfiguredReusableCell(using: rows, for: path, item: item)
      }
    }
    let headerView = UICollectionView.SupplementaryRegistration<LibraryHeader>(elementKind: UICollectionView.elementKindSectionHeader) {
      [weak self] view, _, _ in
      view.show(title: self?.header ?? "", count: nil)
    }
    dataSource.supplementaryViewProvider = { collection, _, path in
      collection.dequeueConfiguredReusableSupplementary(using: headerView, for: path)
    }
  }

  private func makeLayout() -> UICollectionViewCompositionalLayout {
    UICollectionViewCompositionalLayout { [weak self] _, _ in
      let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(LibraryRowCell.height))
      let layout = NSCollectionLayoutSection(group: .vertical(layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)]))
      layout.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 24, trailing: 0)
      if self?.header != nil {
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
    navigationItem.rightBarButtonItem = DashboardMenus.accountItem(session: session) { [weak self] in
      self?.navigationController?.pushViewController(CatalogViewController(), animated: true)
    }
    filterItem.style = store.project == nil ? .plain : .prominent
    var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
    header = nil
    contentUnavailableConfiguration = nil
    switch store.state {
    case .loading:
      snapshot.appendSections([.recent])
      snapshot.appendItems((0..<6).map(Item.skeleton), toSection: .recent)
    case .failed(let error):
      contentUnavailableConfiguration = DashboardMenus.failure(error) { [weak self] in self?.reload() }
    case .loaded:
      guard let layout = store.layout else { break }
      items = Dictionary(layout.recent.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
      if let link = layout.link {
        snapshot.appendSections([.recent])
        snapshot.appendItems([.link(link)], toSection: .recent)
        break
      }
      if !layout.recent.isEmpty {
        if !layout.searching { header = recentTitle() }
        snapshot.appendSections([.recent])
        snapshot.appendItems(layout.recent.map { .row($0.id) }, toSection: .recent)
      }
      if snapshot.numberOfItems == 0 {
        contentUnavailableConfiguration = if layout.searching {
          DashboardMenus.noResults(store.query)
        } else if store.project != nil {
          DashboardMenus.emptyProject { [weak self] in self?.store.project = nil }
        } else {
          DashboardMenus.empty()
        }
      }
    }
    snapshot.reconfigureItems(snapshot.itemIdentifiers)
    dataSource.apply(snapshot, animatingDifferences: false)
    collection.collectionViewLayout.invalidateLayout()
    for case let view as LibraryHeader in collection.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader) {
      view.show(title: header ?? "", count: nil)
    }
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
    let navigation = UINavigationController(rootViewController: sheet)
    navigation.sheetPresentationController?.detents = [.medium(), .large()]
    navigation.sheetPresentationController?.prefersGrabberVisible = true
    present(navigation, animated: true)
  }

  private func entry(at path: IndexPath) -> (ArtifactLink, ArtideckKit.LibraryItem?)? {
    switch dataSource.itemIdentifier(for: path) {
    case .row(let id):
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
    guard let (link, item) = entry(at: indexPath) else { return }
    if item == nil { endSearch() }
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
    endSearch()
    open(link, self)
  }

  private func endSearch() {
    search.searchBar.text = nil
    search.isActive = false
    store.query = ""
  }
}
