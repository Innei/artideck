import ArtideckKit
import UIKit

extension ArtboardViewController {
  func adopt(_ declaration: TweakDeclaration, for board: String) {
    let previous = declarations[board]
    declarations[board] = declaration
    guard let schema = declaration.schema else {
      tweakValues[board] = nil
      return
    }
    let values = Tweaks.reconcile(schema, previous: tweakValues[board] ?? [:], previousSchema: previous?.schema)
    tweakValues[board] = values
    pool.existing(board)?.sendTweaks(values)
  }

  func showTweaks() {
    guard let board = current, let schema = declarations[board]?.schema else { return }
    let panel = TweakPanel(
      schema: schema,
      values: tweakValues[board] ?? schema.defaults,
      onChange: { [weak self] next in
        guard let self, let accepted = Tweaks.values(schema, from: Tweaks.json(next)) else { return nil }
        tweakValues[board] = accepted
        pool.existing(board)?.sendTweaks(accepted)
        return accepted
      },
      onReset: { [weak self] in
        let defaults = Tweaks.reconcile(schema)
        self?.tweakValues[board] = defaults
        self?.pool.existing(board)?.sendTweaks(defaults)
        return defaults
      }
    )
    TweakPanel.present(panel, from: self)
  }
}
