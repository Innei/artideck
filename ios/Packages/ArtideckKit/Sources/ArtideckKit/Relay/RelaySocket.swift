import Foundation

@MainActor
public protocol RelaySocket: AnyObject {
  var onOpen: (() -> Void)? { get set }
  var onMessage: ((String) -> Void)? { get set }
  var onClose: ((_ code: Int?, _ reason: String) -> Void)? { get set }
  func send(_ text: String)
  func close()
}

@MainActor
public protocol RelayScheduler {
  func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) -> RelayTimer
}

@MainActor
public protocol RelayTimer: AnyObject {
  func cancel()
}

@MainActor
final class TaskTimer: RelayTimer {
  private var task: Task<Void, Never>?

  init(_ seconds: Double, _ action: @escaping @MainActor () -> Void) {
    task = Task { @MainActor in
      try? await Task.sleep(for: .seconds(seconds))
      guard !Task.isCancelled else { return }
      action()
    }
  }

  func cancel() {
    task?.cancel()
    task = nil
  }
}

public struct ClockScheduler: RelayScheduler {
  public init() {}

  public func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) -> RelayTimer {
    TaskTimer(seconds, action)
  }
}

@MainActor
public final class URLSessionRelaySocket: NSObject, RelaySocket, URLSessionWebSocketDelegate {
  public var onOpen: (() -> Void)?
  public var onMessage: ((String) -> Void)?
  public var onClose: ((Int?, String) -> Void)?
  private var task: URLSessionWebSocketTask?
  private var session: URLSession?
  private var finished = false

  public init(request: URLRequest) {
    super.init()
    let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)
    self.session = session
    task = session.webSocketTask(with: request)
    task?.resume()
    receive()
  }

  public func send(_ text: String) {
    task?.send(.string(text)) { _ in }
  }

  public func close() {
    finish(code: nil, reason: "")
    task?.cancel(with: .normalClosure, reason: nil)
    session?.invalidateAndCancel()
  }

  private func receive() {
    task?.receive { [weak self] result in
      Task { @MainActor in
        guard let self else { return }
        switch result {
        case .success(.string(let text)):
          self.onMessage?(text)
          self.receive()
        case .success(.data(let data)):
          self.onMessage?(String(decoding: data, as: UTF8.self))
          self.receive()
        case .success:
          self.receive()
        case .failure:
          let code = self.task.map { $0.closeCode == .invalid ? nil : $0.closeCode.rawValue }
          let reason = self.task?.closeReason.map { String(decoding: $0, as: UTF8.self) } ?? ""
          self.finish(code: code ?? nil, reason: reason)
        }
      }
    }
  }

  private func finish(code: Int?, reason: String) {
    guard !finished else { return }
    finished = true
    let close = onClose
    onClose = nil
    close?(code, reason)
  }

  nonisolated public func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
    MainActor.assumeIsolated { onOpen?() }
  }

  nonisolated public func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
    MainActor.assumeIsolated {
      finish(code: closeCode.rawValue, reason: reason.map { String(decoding: $0, as: UTF8.self) } ?? "")
    }
  }
}
