import ArtideckKit
import Foundation
import Lexical
import UIKit

extension NodeType {
  static let artideckImage = NodeType(rawValue: "image")
}

public final class ImageNode: DecoratorNode {
  static let resolvedKey = "artideckSource"

  private(set) var fields: [String: JSONValue] = [:]
  public private(set) var source: URL?

  public required init(_ key: NodeKey?) {
    super.init(key)
  }

  convenience init(fields: [String: JSONValue], source: URL?, key: NodeKey?) {
    self.init(key)
    self.fields = fields
    self.source = source
  }

  public required init(from decoder: Decoder) throws {
    var fields = try NodeFields.decode(from: decoder)
    try super.init(from: decoder)
    source = fields.removeValue(forKey: Self.resolvedKey)?.string.flatMap(URL.init(string:))
    self.fields = fields
  }

  override public func encode(to encoder: Encoder) throws {
    try super.encode(to: encoder)
    try NodeFields.encode(fields, to: encoder)
  }

  override public class func getType() -> NodeType { .artideckImage }

  override public func clone() -> Self {
    Self(fields: fields, source: source, key: key)
  }

  public var src: String { fields["src"]?.string ?? "" }
  public var altText: String { fields["altText"]?.string ?? "" }

  public var aspect: CGFloat {
    guard let width = fields["width"]?.number, let height = fields["height"]?.number, width > 0, height > 0 else { return 9 / 16 }
    return height / width
  }

  override public func createView() -> UIView {
    MainActor.assumeIsolated {
      let view = UIImageView()
      view.contentMode = .scaleAspectFill
      view.clipsToBounds = true
      view.layer.cornerRadius = 10
      view.layer.cornerCurve = .continuous
      view.backgroundColor = DocumentPalette.surface
      return view
    }
  }

  override public func decorate(view: UIView) {
    let label = altText
    let source = source
    MainActor.assumeIsolated {
      guard let view = view as? UIImageView else { return }
      view.accessibilityLabel = label
      guard let source else { return }
      ImageLoader.shared.load(source) { [weak view] image in view?.image = image }
    }
  }

  override public func sizeForDecoratorView(textViewWidth: CGFloat, attributes: [NSAttributedString.Key: Any]) -> CGSize {
    let width = min(textViewWidth, CGFloat(fields["displayWidth"]?.number ?? fields["width"]?.number ?? Double(textViewWidth)))
    return CGSize(width: width, height: ceil(width * aspect))
  }
}

@MainActor
final class ImageLoader {
  static let shared = ImageLoader()
  private let cache = NSCache<NSURL, UIImage>()

  func load(_ url: URL, completion: @escaping (UIImage?) -> Void) {
    if let cached = cache.object(forKey: url as NSURL) {
      completion(cached)
      return
    }
    Task {
      let image = try? await URLSession.shared.data(from: url).0
      let decoded = image.flatMap(UIImage.init(data:))
      if let decoded { cache.setObject(decoded, forKey: url as NSURL) }
      completion(decoded)
    }
  }
}
