import ArtideckKit
import AVFoundation
import UIKit

final class MediaBoardView: UIView, UIScrollViewDelegate, StagedBoard {
  private let scroll = UIScrollView()
  private let content = UIView()
  private let imageView = UIImageView()
  private var player: AVQueuePlayer?
  private var looper: AVPlayerLooper?
  private let playerLayer = AVPlayerLayer()
  private let doubleTap = UITapGestureRecognizer()
  private var loading: Task<Void, Never>?
  private(set) var address: URL?
  private lazy var zoom = BoardZoom(scroll, of: self)
  var onZoom: ((Bool) -> Void)? {
    get { zoom.onChange }
    set { zoom.onChange = newValue }
  }

  var zoomable: Bool {
    get { scroll.pinchGestureRecognizer?.isEnabled ?? false }
    set {
      scroll.pinchGestureRecognizer?.isEnabled = newValue
      doubleTap.isEnabled = newValue
      if !newValue { endZoom() }
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    scroll.frame = bounds
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scroll.delegate = self
    scroll.minimumZoomScale = 1
    scroll.maximumZoomScale = 5
    scroll.bouncesZoom = true
    scroll.showsHorizontalScrollIndicator = false
    scroll.showsVerticalScrollIndicator = false
    scroll.contentInsetAdjustmentBehavior = .never
    addSubview(scroll)
    content.frame = scroll.bounds
    scroll.addSubview(content)
    imageView.contentMode = .scaleAspectFit
    imageView.backgroundColor = .secondarySystemBackground
    content.addSubview(imageView)
    playerLayer.videoGravity = .resizeAspect
    content.layer.addSublayer(playerLayer)
    doubleTap.numberOfTapsRequired = 2
    doubleTap.addTarget(self, action: #selector(toggleZoom(_:)))
    addGestureRecognizer(doubleTap)
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    if zoom.stage == nil { arrange() }
  }

  func place(on stage: BoardStage?) {
    if zoom.lay(out: stage) { arrange() }
  }

  func endZoom() { zoom.end(animated: false) }

  private func arrange() {
    guard scroll.zoomScale == scroll.minimumZoomScale else { return }
    let page = zoom.stage?.page ?? bounds.size
    content.frame = CGRect(origin: .zero, size: page)
    scroll.contentSize = page
    imageView.frame = zoom.stage?.board ?? bounds
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    playerLayer.frame = imageView.frame
    CATransaction.commit()
  }

  func viewForZooming(in scrollView: UIScrollView) -> UIView? { content }
  func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { zoom.began() }
  func scrollViewDidZoom(_ scrollView: UIScrollView) { zoom.changed() }
  func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) { zoom.ended() }

  @objc private func toggleZoom(_ tap: UITapGestureRecognizer) { zoom.toggle(at: tap.location(in: self)) }

  func show(_ board: BoardSpec, url: URL) {
    guard address != url else { return }
    address = url
    endZoom()
    loading?.cancel()
    player?.pause()
    player = nil
    looper = nil
    playerLayer.player = nil
    imageView.image = nil
    switch board.kind {
    case .video:
      let queue = AVQueuePlayer()
      queue.isMuted = true
      looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
      player = queue
      playerLayer.player = queue
      queue.play()
    default:
      loading = Task { [weak self] in
        guard let (data, _) = try? await URLSession.shared.data(from: url), !Task.isCancelled else { return }
        self?.imageView.image = UIImage(data: data)
      }
    }
  }

  func pause() { player?.pause() }
  func resume() { player?.play() }
}
