import Foundation

public struct OpeningPresence: Equatable, Sendable {
  public enum Via: Sendable { case direct, relay }

  public var embedPort: Int?
  public var online: Bool
  public var reconnecting: Bool
  public var via: Via

  public init(embedPort: Int? = nil, online: Bool, reconnecting: Bool = false, via: Via = .relay) {
    self.embedPort = embedPort
    self.online = online
    self.reconnecting = reconnecting
    self.via = via
  }
}

public struct OpeningState: Equatable, Sendable {
  public enum Stage: Sendable { case probing, local, relay, settled }
  public enum Show: Sendable { case loader, local, editor, snapshot }

  public var stage: Stage = .probing
  public var show: Show = .loader
  public var localPort: Int?
  public var editor = false
  public var presence: OpeningPresence?

  public init() {}

  public static let cap: Double = 4
  public static let bareCap: Double = 10
}

public enum OpeningEvent: Equatable, Sendable {
  case probe(ports: [Int]?)
  case presence(OpeningPresence)
  case localPainted
  case editorPainted
  case editorFailed
  case cap
  case localLost
}

extension OpeningState {
  private var offline: Bool {
    guard let presence else { return false }
    return !presence.online && !presence.reconnecting
  }

  private func followed() -> OpeningState {
    var state = self
    switch stage {
    case .local:
      if let presence, presence.online, presence.via == .direct, let port = presence.embedPort {
        if state.localPort == nil { state.localPort = port }
        return state
      }
      let leftLocal = presence.map { $0.online || ($0.via == .relay && !$0.reconnecting) } ?? false
      guard leftLocal else { return state }
      state.stage = .relay
      state.localPort = nil
      return state.followed()
    case .relay:
      if offline {
        state.stage = .settled
        state.show = .snapshot
        return state
      }
      if presence?.online == true, !editor { state.editor = true }
      return state
    case .settled:
      if show == .snapshot, presence?.online == true, !editor { state.editor = true }
      return state
    case .probing:
      return state
    }
  }

  public func step(_ event: OpeningEvent, hasSnapshot: Bool) -> OpeningState {
    var state = self
    switch event {
    case .probe(let ports):
      guard stage == .probing else { return self }
      state.stage = (ports?.isEmpty ?? true) ? .relay : .local
      return state.followed()
    case .presence(let presence):
      state.presence = presence
      return stage == .probing ? state : state.followed()
    case .localPainted:
      guard stage == .local, localPort != nil else { return self }
      state.stage = .settled
      state.show = .local
      return state
    case .editorPainted:
      let waiting = stage == .relay || (stage == .settled && show == .snapshot)
      guard editor, waiting else { return self }
      state.stage = .settled
      state.show = .editor
      return state
    case .cap:
      if stage == .local {
        state.stage = .relay
        state.localPort = nil
        return state.followed()
      }
      guard stage == .relay else { return self }
      if hasSnapshot {
        state.stage = .settled
        state.show = .snapshot
      } else if editor {
        state.stage = .settled
        state.show = .editor
      }
      return state
    case .editorFailed:
      guard stage == .relay, editor else { return self }
      state.stage = .settled
      state.show = hasSnapshot ? .snapshot : .editor
      return state
    case .localLost:
      guard localPort != nil else { return self }
      if stage == .local {
        state.stage = .relay
        state.localPort = nil
        return state.followed()
      }
      state.localPort = nil
      guard show == .local else { return state }
      if presence?.online == true {
        state.show = .editor
        state.editor = true
      } else {
        state.show = .snapshot
      }
      return state
    }
  }
}
