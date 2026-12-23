import Foundation

@testable import HueGame

/// An in-memory Game Center turn-based server shared by fake accounts: the local substitute for two
/// sandbox accounts.
actor FakeTurnBasedServer {
  private var matches: [String: AsyncMatch] = [:]
  private var nextID = 1
  private var listeners: [String: [AsyncStream<String>.Continuation]] = [:]
  /// Friends listed to each player.
  private var friendLists: [String: [Friend]] = [:]

  /// A server where each player id in `friends` lists those friends.
  init(friends: [String: [Friend]] = [:]) { friendLists = friends }

  /// The service as seen by account `playerID`.
  nonisolated func account(_ playerID: String) -> FakeTurnBasedAccount {
    FakeTurnBasedAccount(server: self, playerID: playerID)
  }

  /// Lists `friend` among `player`'s friends.
  func befriend(_ player: String, _ friend: Friend) {
    friendLists[player, default: []].append(friend)
  }

  func friends(of player: String) -> [Friend] { friendLists[player] ?? [] }

  func create(for player: String, invite: String?) -> AsyncMatch {
    let match = AsyncMatch(
      id: "match-\(nextID)", participants: [player, invite], currentSeat: 0, data: Data())
    nextID += 1
    matches[match.id] = match
    return match
  }

  func rematch(_ match: AsyncMatch, by player: String) throws -> AsyncMatch {
    guard let stored = matches[match.id] else { throw TurnBasedError.unknownMatch }
    guard case .ended = stored.status, let seat = stored.seat(of: player) else {
      throw TurnBasedError.badData
    }
    return create(for: player, invite: stored.participants[1 - seat])
  }

  /// Matches `player` is in. Like auto-match, a match waiting on an empty seat is joined by the first
  /// other player who looks while the turn is that seat's.
  func load(for player: String) -> [AsyncMatch] {
    for (id, match) in matches.sorted(by: { $0.key < $1.key }) where match.status == .open {
      guard !match.participants.contains(player), match.participants[match.currentSeat] == nil
      else { continue }
      matches[id]?.participants[match.currentSeat] = player
    }
    return matches.values.filter { $0.participants.contains(player) }.sorted { $0.id < $1.id }
  }

  func update(
    _ match: AsyncMatch, by player: String, data: Data, nextSeat: Int?, status: AsyncMatch.Status
  ) throws -> AsyncMatch {
    guard var stored = matches[match.id] else { throw TurnBasedError.unknownMatch }
    guard stored.status == .open else { throw TurnBasedError.matchEnded }
    guard stored.participants[stored.currentSeat] == player else {
      throw TurnBasedError.notYourTurn
    }
    stored.data = data
    if let nextSeat { stored.currentSeat = nextSeat }
    stored.status = status
    store(stored, changedBy: player)
    return stored
  }

  func resign(_ match: AsyncMatch, by player: String) throws -> AsyncMatch {
    guard var stored = matches[match.id] else { throw TurnBasedError.unknownMatch }
    guard stored.status == .open else { throw TurnBasedError.matchEnded }
    guard let seat = stored.seat(of: player), stored.currentSeat != seat else {
      throw TurnBasedError.badData
    }
    stored.resignedSeat = seat
    store(stored, changedBy: player)
    return stored
  }

  private func store(_ match: AsyncMatch, changedBy player: String) {
    matches[match.id] = match
    // Like Game Center, tell the other participants, not the mover.
    for other in match.participants.compactMap({ $0 }) where other != player {
      for listener in listeners[other] ?? [] { listener.yield(match.id) }
    }
  }

  func events(for player: String) -> AsyncStream<String> {
    let (stream, continuation) = AsyncStream<String>.makeStream()
    listeners[player, default: []].append(continuation)
    return stream
  }
}

/// One account on a `FakeTurnBasedServer`.
struct FakeTurnBasedAccount: TurnBasedService {
  let server: FakeTurnBasedServer
  let playerID: String

  func localPlayerID() async -> String? { playerID }
  func friends() async -> [Friend] { await server.friends(of: playerID) }

  func createMatch(invite: String?) async throws -> AsyncMatch {
    await server.create(for: playerID, invite: invite)
  }

  func rematch(_ match: AsyncMatch) async throws -> AsyncMatch {
    try await server.rematch(match, by: playerID)
  }

  func loadMatches() async throws -> [AsyncMatch] { await server.load(for: playerID) }

  func saveTurn(_ match: AsyncMatch, data: Data) async throws -> AsyncMatch {
    try await server.update(match, by: playerID, data: data, nextSeat: nil, status: .open)
  }

  func endTurn(_ match: AsyncMatch, data: Data, nextSeat: Int) async throws -> AsyncMatch {
    try await server.update(match, by: playerID, data: data, nextSeat: nextSeat, status: .open)
  }

  func endMatch(_ match: AsyncMatch, data: Data, winner: Int?) async throws -> AsyncMatch {
    try await server.update(
      match, by: playerID, data: data, nextSeat: nil, status: .ended(winner: winner))
  }

  func resignOutOfTurn(_ match: AsyncMatch) async throws -> AsyncMatch {
    try await server.resign(match, by: playerID)
  }

  func turnEvents() async -> AsyncStream<String> { await server.events(for: playerID) }
}
