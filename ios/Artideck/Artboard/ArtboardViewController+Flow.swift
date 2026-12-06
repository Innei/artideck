import ArtideckKit
import UIKit

extension ArtboardViewController {
  var flowHere: ArtboardFlow? {
    let flow = ArtboardFlow(canvas: store.payload.canvas, page: store.page)
    return flow.hasFlow ? flow : nil
  }

  func playFlow(at board: String? = nil) {
    guard player == nil, let flow = flowHere,
      let start = board.flatMap({ flow.isFlowBoard($0) ? $0 : nil }) ?? flow.start(focus: store.payload.canvas.focus)
    else { return }
    prefersPager = false
    let player = FlowPlayerViewController(host: self, store: store, flow: flow, start: start)
    self.player = player
    addChild(player)
    player.view.frame = view.bounds
    player.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(player.view)
    player.didMove(toParent: self)
    showPlayerChrome(true)
  }

  func leavePlayer(showing board: String?, byUser: Bool = true) {
    guard let player else { return }
    player.stop()
    player.willMove(toParent: nil)
    player.view.removeFromSuperview()
    player.removeFromParent()
    self.player = nil
    if byUser { prefersPager = true }
    showPlayerChrome(false)
    current = board ?? current
    rebuild(focus: nil)
    navigationItem.rightBarButtonItems?.first?.menu = moreMenu()
  }

  func pick(_ board: String) {
    if let player { player.jump(to: board) } else { go(to: board) }
  }

  func exitArtboard() {
    if let navigation = navigationController, navigation.viewControllers.first !== self {
      navigation.popViewController(animated: true)
    } else {
      dismiss(animated: true)
    }
  }

  func showPlayerChrome(_ playing: Bool) {
    for chrome in [pager, bar, pageControl, swipeHint] as [UIView] { chrome.isHidden = playing }
    navigationController?.setNavigationBarHidden(playing, animated: false)
    navigationController?.interactivePopGestureRecognizer?.isEnabled = !playing
    setNeedsStatusBarAppearanceUpdate()
  }
}
