import ArtideckKit
import AVFoundation
import UIKit

final class MediaBoardView: UIView {
  private let imageView = UIImageView()
  private var player: AVQueuePlayer?
  private var looper: AVPlayerLooper?
  private let playerLayer = AVPlayerLayer()
  private var loading: Task<Void, Never>?
  private(set) var address: URL?

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .secondarySystemBackground
    imageView.contentMode = .scaleAspectFit
    imageView.frame = bounds
    imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(imageView)
    playerLayer.videoGravity = .resizeAspect
    layer.addSublayer(playerLayer)
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    playerLayer.frame = bounds
  }

  func show(_ board: BoardSpec, url: URL) {
    guard address != url else { return }
    address = url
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
