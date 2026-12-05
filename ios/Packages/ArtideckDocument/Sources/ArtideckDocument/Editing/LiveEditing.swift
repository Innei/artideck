import Foundation
import Lexical
import Loro
import LoroBinding

@MainActor
public final class LiveEditing {
  public let sync: LiveSync
  private let binding: LoroBinding

  public var onError: ((Error) -> Void)? {
    get { binding.onError }
    set { binding.onError = newValue }
  }

  public init(editor: Editor, state: LiveDocumentState, contentBase: URL?, transport: LiveDocumentTransport) throws {
    let doc = LoroDoc()
    doc.setRecordTimestamp(record: true)
    _ = try doc.import(bytes: state.snapshot)
    binding = try LoroBinding(editor: editor, doc: doc, codec: DocumentEditor.loroCodec(contentBase: contentBase), commitMessage: Revision.human)
    sync = LiveSync(binding: binding, transport: transport)
  }

  public func sign(_ author: RevisionAuthor?) {
    binding.commitMessage = Revision.message(Revision.human, author: author)
  }

  public func dispose() {
    sync.dispose()
    binding.dispose()
  }
}
