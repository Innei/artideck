import UIKit

enum BarButton {
  static func pill(prominent: Bool, title: String?, image: String? = nil) -> UIButton.Configuration {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .capsule
    config.baseBackgroundColor = prominent ? Palette.accent : .tertiarySystemFill
    config.baseForegroundColor = prominent ? .white : Palette.text
    config.title = title
    config.image = image.map { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)) } ?? nil
    config.imagePadding = 6
    config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18)
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
      var next = attributes
      next.font = .systemFont(ofSize: 16, weight: .semibold)
      return next
    }
    return config
  }
}
