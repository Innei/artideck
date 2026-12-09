import ArtideckKit
import AVFoundation
import UIKit

final class MediaBoardView: UIView, UIScrollViewDelegate {
  private let scroll = UIScrollView()
  private let content = UIView()
  private let imageView = UIImageView()
  private var player: AVQueuePlayer?
  private var looper: AVPlayerLooper?
  private let playerLayer = AVPlayerLayer()
  private let doubleTap = UITapGestureRecognizer()
  private var loading: Task<Void, Never>?
  private(set) var address: URL?
  var onZoom: ((Bool) -> Void)?

  var zoomable: Bool {
    get { scroll.pinchGestureRecognizer?.isEnabled ?? false }
    set {
      scroll.pinchGestureRecognizer?.isEnabled = newValue
      doubleTap.isEnabled = newValue
      if !newValue { resetZoom() }
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .secondarySystemBackground
    scroll.frame = bounds
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scroll.delegate = self
    scroll.minimumZoomScale = 1
    scroll.maximumZoomScale = 4
    scroll.bouncesZoom = true
    scroll.showsHorizontalScrollIndicator = false
    scroll.showsVerticalScrollIndicator = false
    scroll.contentInsetAdjustmentBehavior = .never
    addSubview(scroll)
    content.frame = scroll.bounds
    scroll.addSubview(content)
    imageView.contentMode = .scaleAspectFit
    imageView.frame = content.bounds
    imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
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
    guard scroll.zoomScale == scroll.minimumZoomScale else { return }
    content.frame = scroll.bounds
    scroll.contentSize = scroll.bounds.size
    playerLayer.frame = content.bounds
  }

  func viewForZooming(in scrollView: UIScrollView) -> UIView? { content }

  func scrollViewDidZoom(_ scrollView: UIScrollView) {
    onZoom?(scrollView.zoomScale > scrollView.minimumZoomScale + 0.01)
  }

  @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
    if scroll.zoomScale > scroll.minimumZoomScale + 0.01 {
      scroll.setZoomScale(scroll.minimumZoomScale, animated: true)
      return
    }
    let point = tap.location(in: content)
    let scale: CGFloat = 2.5
    let size = CGSize(width: scroll.bounds.width / scale, height: scroll.bounds.height / scale)
    scroll.zoom(to: CGRect(origin: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2), size: size), animated: true)
  }

  private func resetZoom() {
    guard scroll.zoomScale != scroll.minimumZoomScale else { return }
    scroll.setZoomScale(scroll.minimumZoomScale, animated: false)
  }

  func show(_ board: BoardSpec, url: URL) {
    guard address != url else { return }
    address = url
    resetZoom()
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
