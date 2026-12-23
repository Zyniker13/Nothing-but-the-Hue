import Foundation
@preconcurrency import GameKit
import HueGame

/// ``TurnBasedService`` on GameKit's `GKTurnBasedMatch`.
@MainActor
final class GameKitTurnBased: TurnBasedService {
  private var live: [String: GKTurnBasedMatch] = [:]
  private var players: [String: GKPlayer] = [:]
  private let listener = TurnEventListener()

  init() {}

  func localPlayerID() async -> String? {
    GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.gamePlayerID : nil
  }

  func friends() async -> [Friend] {
    guard GKLocalPlayer.local.isAuthenticated else { return [] }
    // GameKit asks the player once for access to the friend list; a refusal lists nobody.
    guard let loaded = try? await GKLocalPlayer.local.loadFriends() else { return [] }
    for player in loaded { players[player.gamePlayerID] = player }
    return loaded.map { Friend(id: $0.gamePlayerID, name: $0.displayName) }
      .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }

  func createMatch(invite: String?) async throws -> AsyncMatch {
    guard GKLocalPlayer.local.isAuthenticated else { throw TurnBasedError.notSignedIn }
    let request = GKMatchRequest()
    request.minPlayers = 2
    request.maxPlayers = 2
    if let invite, let player = players[invite] { request.recipients = [player] }
    let match = try await GKTurnBasedMatch.find(for: request)
    return try await wrap(match)
  }

  func rematch(_ match: AsyncMatch) async throws -> AsyncMatch {
    let again = try await lookup(match).rematch()
    return try await wrap(again)
  }

  func loadMatches() async throws -> [AsyncMatch] {
    guard GKLocalPlayer.local.isAuthenticated else { throw TurnBasedError.notSignedIn }
    let loaded: [GKTurnBasedMatch]? = try await GKTurnBasedMatch.loadMatches()
    var out: [AsyncMatch] = []
    for match in loaded ?? [] { out.append(try await wrap(match)) }
    return out
  }

  func saveTurn(_ match: AsyncMatch, data: Data) async throws -> AsyncMatch {
    let gk = try lookup(match)
    try await gk.saveCurrentTurn(withMatch: data)
    return try await wrap(gk)
  }

  func endTurn(_ match: AsyncMatch, data: Data, nextSeat: Int) async throws -> AsyncMatch {
    let gk = try lookup(match)
    let next = gk.participants[nextSeat]
    try await gk.endTurn(
      withNextParticipants: [next], turnTimeout: GKTurnTimeoutDefault, match: data)
    return try await wrap(gk)
  }

  func endMatch(_ match: AsyncMatch, data: Data, winner: Int?) async throws -> AsyncMatch {
    let gk = try lookup(match)
    for (seat, participant) in gk.participants.enumerated() where participant.matchOutcome == .none
    {
      participant.matchOutcome = winner == nil ? .tied : (seat == winner ? .won : .lost)
    }
    try await gk.endMatchInTurn(withMatch: data)
    return try await wrap(gk)
  }

  func resignOutOfTurn(_ match: AsyncMatch) async throws -> AsyncMatch {
    let gk = try lookup(match)
    try await gk.participantQuitOutOfTurn(with: .quit)
    return try await wrap(gk)
  }

  func turnEvents() async -> AsyncStream<String> {
    let (stream, continuation) = AsyncStream<String>.makeStream()
    listener.continuations.append(continuation)
    // Registering again is harmless; GameKit keeps one entry.
    GKLocalPlayer.local.register(listener)
    return stream
  }

  private func lookup(_ match: AsyncMatch) throws -> GKTurnBasedMatch {
    guard let gk = live[match.id] else { throw TurnBasedError.unknownMatch }
    return gk
  }

  private func wrap(_ match: GKTurnBasedMatch) async throws -> AsyncMatch {
    live[match.matchID] = match
    let loaded: Data? = try await match.loadMatchData()
    var winner: Int?
    var resigned: Int?
    for (seat, participant) in match.participants.enumerated() {
      if participant.matchOutcome == .won { winner = seat }
      if participant.matchOutcome == .quit { resigned = seat }
      if let player = participant.player { players[player.gamePlayerID] = player }
    }
    let current = match.participants.firstIndex { $0 == match.currentParticipant } ?? 0
    return AsyncMatch(
      id: match.matchID,
      participants: match.participants.map { $0.player?.gamePlayerID },
      names: match.participants.map { $0.player?.displayName },
      currentSeat: current,
      data: loaded ?? Data(),
      status: match.status == .ended ? .ended(winner: winner) : .open,
      resignedSeat: resigned)
  }
}

/// Forwards GameKit's turn events to `GameKitTurnBased.turnEvents()`. GameKit calls it on the main
/// thread.
@MainActor
final class TurnEventListener: NSObject, GKLocalPlayerListener {
  var continuations: [AsyncStream<String>.Continuation] = []

  nonisolated func player(
    _ player: GKPlayer, receivedTurnEventFor match: GKTurnBasedMatch, didBecomeActive: Bool
  ) {
    let id = match.matchID
    MainActor.assumeIsolated { for continuation in continuations { continuation.yield(id) } }
  }

  nonisolated func player(_ player: GKPlayer, matchEnded match: GKTurnBasedMatch) {
    let id = match.matchID
    MainActor.assumeIsolated { for continuation in continuations { continuation.yield(id) } }
  }
}
