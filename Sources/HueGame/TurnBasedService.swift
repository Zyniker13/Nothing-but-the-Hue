import Foundation

/// A two-player Game Center turn-based match as the game sees it. The match data
/// is the game record (`DuelRecord`); this type only knows seats, whose turn it is, and how
/// the match ended.
public struct AsyncMatch: Sendable, Equatable, Identifiable {
  public enum Status: Sendable, Equatable {
    case open
    /// Ended; `winner` is the winning seat, nil for a draw.
    case ended(winner: Int?)
  }

  public let id: String
  /// Player ids by seat; nil is a seat Game Center has not filled yet.
  public var participants: [String?]
  /// Display names by seat, where Game Center knows them.
  public var names: [String?]
  /// The seat whose turn it is.
  public var currentSeat: Int
  /// The encoded game record; empty before the first save.
  public var data: Data
  public var status: Status
  /// The seat that resigned while it was not its turn, so the other seat ends the match on its turn.
  public var resignedSeat: Int?

  public init(
    id: String, participants: [String?], names: [String?]? = nil, currentSeat: Int, data: Data,
    status: Status = .open, resignedSeat: Int? = nil
  ) {
    self.id = id
    self.participants = participants
    self.names = names ?? participants.map { _ in nil }
    self.currentSeat = currentSeat
    self.data = data
    self.status = status
    self.resignedSeat = resignedSeat
  }

  /// The seat `player` sits in.
  public func seat(of player: String) -> Int? { participants.firstIndex(of: player) }
}

/// A Game Center friend who can be invited.
public struct Friend: Sendable, Hashable, Identifiable {
  public let id: String
  public let name: String

  public init(id: String, name: String) {
    self.id = id
    self.name = name
  }
}

/// Errors from a turn-based match.
public enum TurnBasedError: Error, Equatable, Sendable {
  case notSignedIn
  case notYourTurn
  case matchEnded
  case unknownMatch
  case badData
}

/// The turn-based service for one signed-in account. GameKit's `GKTurnBasedMatch`
/// in the app (`GameKitTurnBased`); `FakeTurnBasedServer` accounts in tests.
public protocol TurnBasedService: Sendable {
  /// The signed-in player's id.
  func localPlayerID() async -> String?
  /// The local player's Game Center friends, for an invitation. Empty when GameKit may not list them.
  func friends() async -> [Friend]
  /// A new match with the local player in seat 0. `invite` names a friend for seat 1; nil leaves seat 1
  /// to auto-match. Game Center asks seat 1 when the turn first passes to it.
  func createMatch(invite: String?) async throws -> AsyncMatch
  /// A new match with the same players as an ended one, the local player in seat 0 to move.
  func rematch(_ match: AsyncMatch) async throws -> AsyncMatch
  /// The local player's matches, freshly loaded.
  func loadMatches() async throws -> [AsyncMatch]
  /// Save `data` without passing the turn.
  func saveTurn(_ match: AsyncMatch, data: Data) async throws -> AsyncMatch
  /// Pass the turn to `nextSeat` with `data`.
  func endTurn(_ match: AsyncMatch, data: Data, nextSeat: Int) async throws -> AsyncMatch
  /// End the match on the local player's turn; `winner` is the winning seat, nil a draw.
  func endMatch(_ match: AsyncMatch, data: Data, winner: Int?) async throws -> AsyncMatch
  /// Resign while it is the other player's turn; the other player ends the match on their turn.
  func resignOutOfTurn(_ match: AsyncMatch) async throws -> AsyncMatch
  /// The ids of matches another player changed, as they happen (GameKit's `GKLocalPlayerListener` in
  /// the app), so the match on screen updates by itself.
  func turnEvents() async -> AsyncStream<String>
}
