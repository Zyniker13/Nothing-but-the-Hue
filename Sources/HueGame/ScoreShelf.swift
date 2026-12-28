import Foundation

/// This device's scorebook beside those of the player's other devices.
///
/// Each device writes only its own book, so two that play while out of touch
/// never overwrite each other.
public struct ScoreShelf: Sendable {
  private static let prefix = "scores."

  public let device: String
  public private(set) var own: Scorebook
  private var others: [String: Scorebook] = [:]
  /// Every device's results together.
  public private(set) var all: Scorebook

  public init(device: String, own: Scorebook) {
    self.device = device
    self.own = own
    all = own
  }

  public mutating func add(_ match: Match) {
    own.add(match, known: all)
    combine()
  }

  /// This device's book as the shared store should get it, or nil when the
  /// store has it already. The books are compared, not their bytes: one book
  /// can be written in more than one way, and two devices that kept rewriting
  /// theirs would wake each other forever.
  public func entry(missingFrom store: [String: Data]) -> (key: String, data: Data)? {
    let key = Self.prefix + device
    let stored = store[key].flatMap { try? JSONDecoder().decode(Scorebook.self, from: $0) }
    guard stored != own, let data = try? JSONEncoder().encode(own) else { return nil }
    return (key, data)
  }

  /// Takes in everything the shared store holds. A book from a newer version
  /// that can't be read is left out, and left alone.
  public mutating func take(_ store: [String: Data]) {
    others = [:]
    for (key, data) in store where key.hasPrefix(Self.prefix) && key != Self.prefix + device {
      others[key] = try? JSONDecoder().decode(Scorebook.self, from: data)
    }
    combine()
  }

  private mutating func combine() {
    all = Scorebook.combining([own] + others.sorted { $0.key < $1.key }.map(\.value))
  }
}
