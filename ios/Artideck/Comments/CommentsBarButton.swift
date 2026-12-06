import ArtideckKit
import UIKit

@MainActor
final class CommentsBarButton {
  private let button = UIButton(type: .system)
  let item: UIBarButtonItem

  init(action: @escaping () -> Void) {
    var config = UIButton.Configuration.plain()
    config.image = UIImage(systemName: "text.bubble")
    config.imagePadding = 4
    config.baseForegroundColor = Palette.text
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var attributes = attributes
      attributes.font = .scaled(15, .medium, .digits)
      return attributes
    }
    button.configuration = config
    button.maximumContentSizeCategory = TypeRange.chrome
    button.followsTextSize()
    button.accessibilityLabel = String(localized: "comments.title")
    button.addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    item = UIBarButtonItem(customView: button)
  }

  func show(count: Int) {
    button.configuration?.title = count > 0 ? "\(count)" : nil
    button.accessibilityValue = count > 0 ? "\(count)" : nil
  }
}
