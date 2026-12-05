@testable import ArtideckKit
import Foundation

@MainActor
final class FakeSocket: RelaySocket {
  var onOpen: (() -> Void)?
  var onMessage: ((String) -> Void)?
  var onClose: ((Int?, String) -> Void)?
  private(set) var sent: [String] = []
  private(set) var closed = false

  func send(_ text: String) { sent.append(text) }
  func close() { closed = true }

  func opened() { onOpen?() }
  func receive(_ text: String) { onMessage?(text) }
  func drop(code: Int? = nil, reason: String = "") { onClose?(code, reason) }

  var requests: [JSONValue] {
    sent.compactMap { try? JSONDecoder().decode(JSONValue.self, from: Data($0.utf8)) }
  }
}

@MainActor
final class ManualClock: RelayScheduler {
  final class Timer: RelayTimer {
    let at: Double
    let action: @MainActor () -> Void
    var cancelled = false

    init(at: Double, action: @escaping @MainActor () -> Void) {
      self.at = at
      self.action = action
    }

    func cancel() { cancelled = true }
  }

  private(set) var now: Double = 0
  private var timers: [Timer] = []

  func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) -> RelayTimer {
    let timer = Timer(at: now + seconds, action: action)
    timers.append(timer)
    return timer
  }

  var waiting: [Double] { timers.filter { !$0.cancelled }.map { $0.at - now }.sorted() }

  func advance(_ seconds: Double) {
    let end = now + seconds
    while let next = timers.filter({ !$0.cancelled && $0.at <= end }).min(by: { $0.at < $1.at }) {
      now = next.at
      next.cancelled = true
      next.action()
    }
    now = end
  }
}
