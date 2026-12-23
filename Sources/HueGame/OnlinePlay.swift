import Foundation
import HueCore

/// Plays duels through a `TurnBasedService`. The match data is a
/// `DuelRecord`; seat 0 is the side that goes first.
///
/// The record holds both players' moves, so it also holds which chip each of
/// them kept. The app never shows that, but Game Center does not hide it from
/// someone who takes the data apart. See `docs/DECISIONS.md`, number 6.
public struct OnlinePlay: Sendable {
  public enum Status: Hashable, Sendable {
    case yourMove
    case waiting
    case finished
    case resigned(bySelf: Bool)
  }

  public let service: any TurnBasedService

  public init(service: any TurnBasedService) { self.service = service }

  /// The duel in `match` as the local player sees it. A new match has no data
  /// yet, and the player who made it lays the table from `newSeed`.
  public func duel(in match: AsyncMatch, newSeed: UInt64) async throws -> Match {
    let side = try await side(in: match)
    let mode = Mode.online(matchID: match.id, local: side)
    if match.data.isEmpty { return Match(mode: mode, seed: newSeed) }
    return try Match(mode: mode, record: DuelRecord(data: match.data))
  }

  /// Sends the local player's move, and passes the turn when the rival is
  /// next to move.
  public func send(_ duel: Match, in match: AsyncMatch) async throws -> AsyncMatch {
    let side = try await side(in: match)
    let data = duel.record.encoded()
    guard let mover = duel.duel.mover else {
      guard case .over(let outcome) = duel.duel.phase else { throw TurnBasedError.badData }
      return try await service.endMatch(match, data: data, winner: outcome.winner?.rawValue)
    }
    if mover == side { return try await service.saveTurn(match, data: data) }
    return try await service.endTurn(match, data: data, nextSeat: mover.rawValue)
  }

  public func resign(_ match: AsyncMatch) async throws -> AsyncMatch {
    let side = try await side(in: match)
    if match.currentSeat == side.rawValue {
      return try await service.endMatch(match, data: match.data, winner: side.rival.rawValue)
    }
    return try await service.resignOutOfTurn(match)
  }

  /// Ends a match the rival has walked out of. Game Center lets only the
  /// player whose turn it is do that.
  public func settle(_ match: AsyncMatch) async throws -> AsyncMatch {
    let side = try await side(in: match)
    guard match.status == .open, match.resignedSeat == side.rival.rawValue,
      match.currentSeat == side.rawValue
    else { return match }
    return try await service.endMatch(match, data: match.data, winner: side.rawValue)
  }

  public func status(of match: AsyncMatch) async throws -> Status {
    let side = try await side(in: match)
    if let seat = match.resignedSeat { return .resigned(bySelf: seat == side.rawValue) }
    if case .ended = match.status { return .finished }
    return match.currentSeat == side.rawValue ? .yourMove : .waiting
  }

  private func side(in match: AsyncMatch) async throws -> Side {
    guard let me = await service.localPlayerID() else { throw TurnBasedError.notSignedIn }
    guard let seat = match.seat(of: me), let side = Side(rawValue: seat) else {
      throw TurnBasedError.badData
    }
    return side
  }
}
