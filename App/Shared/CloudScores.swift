import Foundation

/// The small store that iCloud keeps in step between a player's devices.
/// Without iCloud it is empty and stays on this device.
@MainActor
struct CloudScores {
  private var store: NSUbiquitousKeyValueStore { .default }

  func read() -> [String: Data] {
    store.dictionaryRepresentation.compactMapValues { $0 as? Data }
  }

  func write(_ entry: (key: String, data: Data)) {
    store.set(entry.data, forKey: entry.key)
  }

  /// Fires when another device's scores arrive, or the iCloud account changes.
  func changes() -> AsyncStream<Void> {
    let (stream, change) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    let watch = Task { @MainActor in
      let name = NSUbiquitousKeyValueStore.didChangeExternallyNotification
      for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
        change.yield()
      }
    }
    change.onTermination = { _ in watch.cancel() }
    store.synchronize()
    return stream
  }
}
