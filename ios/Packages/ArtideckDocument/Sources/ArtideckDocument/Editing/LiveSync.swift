import ArtideckKit
import Foundation
import Loro
import LoroBinding

public struct LiveDocumentState: Sendable {
  public var lineage: String
  public var snapshot: Data

  public init(lineage: String, snapshot: Data) {
    self.lineage = lineage
    self.snapshot = snapshot
  }
}

@MainActor
public protocol LiveDocumentTransport: AnyObject {
  func state() async throws -> LiveDocumentState
  func update(_ bytes: Data) async throws
}

@MainActor
public final class LiveSync {
  public static let batch = 0.1
  public static let retry = 1.0
  public static let maxRetry = 30.0

  public var onOffline: ((Bool) -> Void)?
  public var onLineageChanged: (() -> Void)?

  private let binding: LoroBinding
  private let transport: LiveDocumentTransport
  private let scheduler: RelayScheduler
  private var sent: VersionVector?
  private var timer: RelayTimer?
  private var retryTimer: RelayTimer?
  private var retryDelay = LiveSync.retry
  private var inFlight = false
  private var syncing = false
  private var needsSend = false
  private var generation = 0
  private var disposed = false

  public init(binding: LoroBinding, transport: LiveDocumentTransport, scheduler: RelayScheduler = ClockScheduler()) {
    self.binding = binding
    self.transport = transport
    self.scheduler = scheduler
    sent = binding.doc.oplogVv()
    binding.onLocalChange = { [weak self] in self?.schedule() }
  }

  public func start() {
    Task { await resync(resend: false) }
  }

  public func opened() {
    retryDelay = Self.retry
    Task { await resync(resend: true) }
  }

  public func received(_ bytes: Data) {
    guard !disposed else { return }
    do {
      try binding.import(bytes)
    } catch {
      Task { await resync(resend: true) }
    }
  }

  public func close() async {
    guard !disposed else { return }
    let doc = binding.doc
    let pending = sent.map { !doc.oplogVv().eq(other: $0) } ?? true
    dispose()
    guard pending, let bytes = try? doc.export(mode: .updates(from: sent ?? VersionVector())) else { return }
    try? await transport.update(bytes)
  }

  public func dispose() {
    disposed = true
    timer?.cancel()
    retryTimer?.cancel()
    binding.onLocalChange = nil
  }

  private func current(_ run: Int) -> Bool { !disposed && run == generation }

  private func schedule() {
    needsSend = true
    guard !disposed, !syncing, !inFlight, retryTimer == nil else { return }
    timer?.cancel()
    timer = scheduler.after(Self.batch) { [weak self] in
      Task { await self?.send() }
    }
  }

  private func send() async {
    timer = nil
    guard !disposed, !syncing, !inFlight, retryTimer == nil else { return }
    let run = generation
    let doc = binding.doc
    guard let bytes = try? doc.export(mode: .updates(from: sent ?? VersionVector())) else { return }
    let to = doc.oplogVv()
    needsSend = false
    inFlight = true
    do {
      try await transport.update(bytes)
      guard current(run) else { return }
      sent = to
      retryDelay = Self.retry
      onOffline?(false)
    } catch {
      guard current(run) else { return }
      onOffline?(true)
      retrySync()
    }
    guard current(run) else { return }
    inFlight = false
    if needsSend { schedule() }
  }

  private func retrySync() {
    timer?.cancel()
    timer = nil
    guard retryTimer == nil else { return }
    retryTimer = scheduler.after(retryDelay) { [weak self] in
      self?.retryTimer = nil
      Task { await self?.resync(resend: true) }
    }
    retryDelay = min(retryDelay * 2, Self.maxRetry)
  }

  private func resync(resend: Bool) async {
    guard !disposed else { return }
    generation += 1
    let run = generation
    timer?.cancel()
    timer = nil
    retryTimer?.cancel()
    retryTimer = nil
    inFlight = false
    syncing = true
    do {
      let state = try await transport.state()
      guard current(run) else { return }
      guard state.lineage == binding.lineage else {
        syncing = false
        onLineageChanged?()
        return
      }
      try binding.import(state.snapshot)
      if resend {
        sent = nil
        needsSend = true
      }
      syncing = false
      if needsSend { schedule() }
    } catch {
      guard current(run) else { return }
      syncing = false
      onOffline?(true)
      retrySync()
    }
  }
}
