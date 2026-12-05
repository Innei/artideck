import ArtideckKit
import UIKit
import UniformTypeIdentifiers

final class ColdLaunchViewController: UIViewController {
  private let onLink: (ArtifactLink) -> Void
  private let pasteNote = UILabel()
  private lazy var pasteButton: UIPasteControl = {
    let config = UIPasteControl.Configuration()
    config.displayMode = .iconAndLabel
    config.cornerStyle = .capsule
    config.baseBackgroundColor = Palette.text
    config.baseForegroundColor = Palette.background
    let control = UIPasteControl(configuration: config)
    control.target = self
    return control
  }()
  private let accountTitle = UILabel()
  private let accountDetail = UILabel()
  private let signOutButton = UIButton(type: .system)
  private let session = AppSession.shared

  init(onLink: @escaping (ArtifactLink) -> Void) {
    self.onLink = onLink
    super.init(nibName: nil, bundle: nil)
    pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.url.identifier, UTType.plainText.identifier])
  }

  required init?(coder: NSCoder) { nil }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setNavigationBarHidden(true, animated: animated)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    navigationController?.setNavigationBarHidden(false, animated: animated)
  }

  override func paste(itemProviders: [NSItemProvider]) {
    Task { @MainActor in
      for provider in itemProviders {
        if let link = await Self.link(in: provider) {
          pasteNote.isHidden = true
          onLink(link)
          return
        }
      }
      pasteNote.isHidden = false
    }
  }

  private static func link(in provider: NSItemProvider) async -> ArtifactLink? {
    if provider.canLoadObject(ofClass: URL.self), let url = await load(URL.self, from: provider) {
      return ArtifactLink(url: url) ?? ArtifactLink(text: url.absoluteString)
    }
    if provider.canLoadObject(ofClass: String.self), let text = await load(String.self, from: provider) {
      return ArtifactLink(text: text)
    }
    return nil
  }

  private static func load<T: _ObjectiveCBridgeable & Sendable>(_ type: T.Type, from provider: NSItemProvider) async -> T?
  where T._ObjectiveCType: NSItemProviderReading {
    await withCheckedContinuation { continuation in
      _ = provider.loadObject(ofClass: type) { value, _ in continuation.resume(returning: value) }
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.background

    let wordmark = UILabel()
    wordmark.text = "Artideck"
    wordmark.font = .systemFont(ofSize: 17, weight: .bold)
    wordmark.textColor = Palette.text

    let tile = UIView()
    tile.backgroundColor = Palette.surface
    tile.layer.cornerRadius = 16
    tile.layer.cornerCurve = .continuous
    let glyph = UIImageView(image: UIImage(systemName: "link", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .medium)))
    glyph.tintColor = Palette.textSecondary
    glyph.translatesAutoresizingMaskIntoConstraints = false
    tile.addSubview(glyph)

    let title = UILabel()
    title.text = String(localized: "cold.title")
    title.font = .systemFont(ofSize: 28, weight: .bold)
    title.textColor = Palette.text
    title.numberOfLines = 0
    title.adjustsFontForContentSizeCategory = true

    let body = UILabel()
    body.attributedText = Self.hint()
    body.numberOfLines = 0

    pasteNote.text = String(localized: "cold.notALink")
    pasteNote.font = .systemFont(ofSize: 13)
    pasteNote.textColor = Palette.textSecondary
    pasteNote.numberOfLines = 0
    pasteNote.isHidden = true

    accountTitle.font = .systemFont(ofSize: 15)
    accountTitle.textColor = Palette.text
    accountDetail.font = .systemFont(ofSize: 13)
    accountDetail.textColor = Palette.textTertiary
    accountDetail.numberOfLines = 0
    var signOut = UIButton.Configuration.plain()
    signOut.contentInsets = .zero
    signOut.attributedTitle = AttributedString(
      String(localized: "account.signOut"),
      attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 15)])
    )
    signOutButton.configuration = signOut
    signOutButton.tintColor = Palette.accent
    signOutButton.addAction(UIAction { [weak self] _ in self?.signOut() }, for: .primaryActionTriggered)

    let separator = UIView()
    separator.backgroundColor = Palette.separator

    let center = UIStackView(arrangedSubviews: [tile, title, body, pasteButton, pasteNote])
    center.axis = .vertical
    center.alignment = .leading
    center.setCustomSpacing(24, after: tile)
    center.setCustomSpacing(10, after: title)
    center.setCustomSpacing(28, after: body)
    center.setCustomSpacing(12, after: pasteButton)

    let accountText = UIStackView(arrangedSubviews: [accountTitle, accountDetail])
    accountText.axis = .vertical
    accountText.spacing = 2
    let account = UIStackView(arrangedSubviews: [accountText, signOutButton])
    account.axis = .horizontal
    account.alignment = .center
    account.spacing = 12
    signOutButton.setContentHuggingPriority(.required, for: .horizontal)
    signOutButton.setContentCompressionResistancePriority(.required, for: .horizontal)

    for item in [wordmark, center, separator, account] {
      item.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(item)
    }
    let guide = view.safeAreaLayoutGuide
    let readable = view.readableContentGuide
    NSLayoutConstraint.activate([
      wordmark.topAnchor.constraint(equalTo: guide.topAnchor, constant: 16),
      wordmark.leadingAnchor.constraint(equalTo: readable.leadingAnchor, constant: 4),

      tile.widthAnchor.constraint(equalToConstant: 56),
      tile.heightAnchor.constraint(equalToConstant: 56),
      glyph.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
      glyph.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
      pasteButton.heightAnchor.constraint(equalToConstant: 50),

      center.leadingAnchor.constraint(equalTo: readable.leadingAnchor, constant: 4),
      center.trailingAnchor.constraint(equalTo: readable.trailingAnchor, constant: -4),
      center.centerYAnchor.constraint(equalTo: guide.centerYAnchor, constant: -20),

      separator.leadingAnchor.constraint(equalTo: center.leadingAnchor),
      separator.trailingAnchor.constraint(equalTo: center.trailingAnchor),
      separator.heightAnchor.constraint(equalToConstant: 0.5),
      account.topAnchor.constraint(equalTo: separator.bottomAnchor, constant: 16),
      account.leadingAnchor.constraint(equalTo: center.leadingAnchor),
      account.trailingAnchor.constraint(equalTo: center.trailingAnchor),
      account.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -24),
    ])
    for item in [title, body, pasteButton as UIView, pasteNote] {
      item.widthAnchor.constraint(equalTo: center.widthAnchor).isActive = true
    }
  }

  override func updateProperties() {
    super.updateProperties()
    if let login = session.account?.login {
      accountTitle.text = String(localized: "account.signedIn")
      accountDetail.text = "@\(login)"
      signOutButton.isHidden = false
    } else {
      accountTitle.text = String(localized: "account.signedOut")
      accountDetail.text = String(localized: "account.signedOutHint")
      signOutButton.isHidden = true
    }
  }

  private func signOut() {
    signOutButton.isEnabled = false
    Task {
      await session.signOut()
      signOutButton.isEnabled = true
    }
  }

  private static func hint() -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = 25
    paragraph.maximumLineHeight = 25
    let base: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(ofSize: 17),
      .foregroundColor: Palette.textSecondary,
      .paragraphStyle: paragraph,
    ]
    let sample = "artideck.dev/a/…"
    let text = String(localized: "cold.hint \(sample)")
    let result = NSMutableAttributedString(string: text, attributes: base)
    if let range = text.range(of: sample) {
      result.addAttributes(
        [
          .font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular),
          .foregroundColor: Palette.text,
        ],
        range: NSRange(range, in: text)
      )
    }
    return result
  }
}
