import Foundation
import HueCore

/// A duel as it is saved, resumed, and sent to a Game Center opponent: the
/// seed of its table and the moves so far.
public struct DuelRecord: Codable, Hashable, Sendable {
  /// Raised whenever an old record would no longer replay the same way.
  public static let currentRules = 1

  public let rules: Int
  public let seed: UInt64
  public private(set) var moves: [Move]

  public init(seed: UInt64) {
    rules = Self.currentRules
    self.seed = seed
    moves = []
  }

  public enum Problem: Error, Hashable, Sendable {
    /// The other player's app plays by newer rules.
    case needsNewerApp
    case damaged
  }

  /// Replays the record. Every move is checked again, so a damaged or altered
  /// record is refused rather than half believed.
  public func replay(with dealer: Dealer = .standard) throws(Problem) -> Duel {
    guard rules == Self.currentRules else {
      throw rules > Self.currentRules ? .needsNewerApp : .damaged
    }
    do {
      return try Duel(board: dealer.board(seed: seed), moves: moves)
    } catch {
      throw .damaged
    }
  }

  public mutating func append(_ move: Move) { moves.append(move) }

  public func encoded() -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    // The record holds only integers and strings, which always encode.
    return try! encoder.encode(self)
  }

  public init(data: Data) throws(Problem) {
    do {
      self = try JSONDecoder().decode(DuelRecord.self, from: data)
    } catch {
      throw .damaged
    }
  }
}

extension Dealer {
  /// The dealer every duel uses, so a seed means one table everywhere.
  public static let standard = Dealer()
}
