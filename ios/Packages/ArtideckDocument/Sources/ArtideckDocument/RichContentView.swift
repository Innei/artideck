import ArtideckKit
import Lexical
import UIKit

@MainActor
public final class RichContentView: UIView {
  private let lexicalView = LexicalView(editorConfig: DocumentEditor.config(), featureFlags: FeatureFlags())
  private var blocks: BlockState!
  private var sizeObservation: NSKeyValueObservation?
  private var measuredWidth: CGFloat = 0

  public var onOpenURL: ((URL) -> Void)? {
    get { blocks.openURL }
    set { blocks.openURL = newValue }
  }

  public var blockPage: BlockPage? {
    get { blocks.page }
    set { blocks.page = newValue }
  }

  public override init(frame: CGRect) {
    super.init(frame: frame)
    blocks = BlockState(editor: lexicalView.editor)
    let textView = lexicalView.textView
    textView.isEditable = false
    textView.isScrollEnabled = false
    textView.backgroundColor = .clear
    textView.textContainerInset = .zero
    textView.textContainer.lineFragmentPadding = 0
    lexicalView.frame = bounds
    lexicalView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(lexicalView)
    followTextSize()
    sizeObservation = textView.observe(\.contentSize, options: [.new]) { [weak self] _, _ in
      MainActor.assumeIsolated { self?.invalidateIntrinsicContentSize() }
    }
  }

  required init?(coder: NSCoder) { nil }

  private func followTextSize() {
    registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
      let editor = self.lexicalView.editor
      DocumentTheme.apply(to: editor.getTheme(), in: self.traitCollection)
      try? editor.setEditorState(editor.getEditorState())
    }
  }

  public func load(_ state: JSONValue, contentBase: URL?) throws {
    try DocumentEditor.load(state, contentBase: contentBase, into: lexicalView.editor)
  }

  public override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.width != measuredWidth else { return }
    measuredWidth = bounds.width
    invalidateIntrinsicContentSize()
  }

  public override var intrinsicContentSize: CGSize {
    guard measuredWidth > 0 else { return CGSize(width: UIView.noIntrinsicMetric, height: 0) }
    let fitting = lexicalView.textView.sizeThatFits(CGSize(width: measuredWidth, height: .greatestFiniteMagnitude))
    return CGSize(width: UIView.noIntrinsicMetric, height: ceil(fitting.height))
  }
}
