import Foundation
import HueCore
import HueGame
import Observation

@MainActor
@Observable
final class AppModel {
  /// The duel on screen.
  private(set) var match: Match?
  /// The last unfinished duel on this device, offered on the home screen.
  private(set) var savedMatch: Match?
  private var shelf: ScoreShelf
  /// Scores from all of the player's devices.
  var scorebook: Scorebook { shelf.all }
  /// What the player has pointed at but not yet asked or called.
  var pointing = Lesson.Pointing() {
    didSet {
      if let color = pointing.color, color != oldValue.color, let match {
        emit(.color(match.view.table.color(color)))
      } else if let name = pointing.name, name != oldValue.name {
        emit(.tap)
      }
    }
  }
  /// The cards picked for an answer that has not been given yet.
  var colorCard: ColorCard? { didSet { if colorCard != nil { emit(.tap) } } }
  var nameCard: NameCard? { didSet { if nameCard != nil { emit(.tap) } } }
  /// Two people share the device, and it is changing hands.
  private(set) var isPassing = false
  /// Something the player needs to be told.
  var problem: String?

  var colorOrder: ColorOrder { didSet { store.save(colorOrder, as: .colorOrder) } }
  var nameOrder: NameOrder { didSet { store.save(nameOrder, as: .nameOrder) } }

  /// The newest thing to be heard and felt. The number tells two alike apart.
  private(set) var latestCue: (number: Int, cue: Cue)?
  var playsSounds: Bool { didSet { store.save(playsSounds, as: .playsSounds) } }

  private(set) var online: OnlinePlay?
  private(set) var onlineMatches: [AsyncMatch] = []
  private(set) var onlineStatus: [String: OnlinePlay.Status] = [:]
  /// Whether Game Center has answered, and with a signed-in player.
  private(set) var isSignedIn = false
  private(set) var isSending = false
  private var openOnlineMatch: AsyncMatch?

  private let store: Store
  private let options: LaunchOptions
  private let speaker = Speaker()
  private let cloud = CloudScores()
  private var botTurn: Task<Void, Never>?

  init(options: LaunchOptions = .current) {
    self.options = options
    let store = Store(defaults: options.defaults)
    self.store = store
    let device = store.load(.device, as: String.self) ?? UUID().uuidString
    store.save(device, as: .device)
    shelf = ScoreShelf(
      device: device, own: store.load(.scorebook, as: Scorebook.self) ?? Scorebook())
    colorOrder = store.load(.colorOrder, as: ColorOrder.self) ?? .table
    nameOrder = store.load(.nameOrder, as: NameOrder.self) ?? .alphabet
    savedMatch = store.load(.match, as: Match.self)
    playsSounds = store.load(.playsSounds, as: Bool.self) ?? true
  }

  var today: Day { Day(Date(), in: .current) }

  // MARK: Starting and leaving

  func start(_ mode: Mode) {
    show(Match(mode: mode, seed: options.seed ?? UInt64.random(in: .min ... .max)))
  }

  func resume() {
    if let savedMatch { show(savedMatch) }
  }

  func leave() {
    botTurn?.cancel()
    match = nil
    openOnlineMatch = nil
    clearChoices()
    Task { await refreshOnline() }
  }

  /// Another duel of the same sort, with the first turn changing sides.
  func playAgain() {
    guard let match else { return }
    switch match.mode {
    case .bot(let skill, let human): start(.bot(skill, human: human.rival))
    case .passing: start(.passing)
    case .lesson: start(.bot(.apprentice, human: .first))
    case .daily, .online: leave()
    }
  }

  private func show(_ next: Match) {
    botTurn?.cancel()
    clearChoices()
    match = next
    isPassing = next.mode == .passing && !next.isOver
    save(next)
    runBot()
  }

  private func clearChoices() {
    pointing = .init()
    colorCard = nil
    nameCard = nil
  }

  private func save(_ match: Match) {
    if case .online = match.mode { return }
    savedMatch = match.isOver ? nil : match
    store.save(savedMatch, as: .match)
  }

  // MARK: Playing

  func play(_ move: Move) {
    guard var next = match, !isSending else { return }
    let mover = next.duel.mover
    do {
      try next.play(move)
    } catch {
      problem = "That move isn’t open to you now."
      return
    }
    clearChoices()
    if let match, let cue = Cue.after(match, next) { emit(cue) }
    if next.mode == .passing, next.duel.mover != mover, !next.isOver { isPassing = true }
    match = next
    if next.isOver { score(next) }
    save(next)
    if openOnlineMatch != nil { send(next) } else { runBot() }
  }

  private func emit(_ cue: Cue) {
    latestCue = ((latestCue?.number ?? 0) + 1, cue)
    if playsSounds && !options.isSilent { speaker.play(cue) }
  }

  private func score(_ finished: Match) {
    shelf.add(finished)
    store.save(shelf.own, as: .scorebook)
    shareScores()
  }

  // MARK: iCloud

  /// Follows the scores of the player's other devices while the app is open.
  func watchCloud() async {
    guard options.usesCloud else { return }
    let changes = cloud.changes()
    shelf.take(cloud.read())
    shareScores()
    for await _ in changes {
      shelf.take(cloud.read())
      // After a change of account, the new one doesn't have this book yet.
      shareScores()
    }
  }

  private func shareScores() {
    guard options.usesCloud, let entry = shelf.entry(missingFrom: cloud.read()) else { return }
    cloud.write(entry)
  }

  func takeDevice() { isPassing = false }

  private func runBot() {
    botTurn?.cancel()
    guard let thinking = match, thinking.botToMove != nil else { return }
    let pause = options.botPause
    botTurn = Task { [weak self] in
      async let move = Task.detached { thinking.botMove() }.value
      try? await Task.sleep(for: pause)
      guard let move = await move, !Task.isCancelled, let self, self.match == thinking else {
        return
      }
      self.play(move)
    }
  }

  // MARK: Game Center

  /// Signs in and then follows the player's matches for as long as the app
  /// is open.
  func watchOnline() async {
    guard online == nil, options.usesGameCenter else { return }
    let service = GameKitTurnBased()
    online = OnlinePlay(service: service)
    GameCenter.shared.signIn { [weak self] in
      Task { await self?.refreshOnline() }
    }
    for await id in await service.turnEvents() {
      await refreshOnline()
      if openOnlineMatch?.id == id, let fresh = onlineMatches.first(where: { $0.id == id }) {
        await open(fresh)
      }
    }
  }

  func refreshOnline() async {
    guard let online else { return }
    isSignedIn = await online.service.localPlayerID() != nil
    guard isSignedIn else { return }
    do {
      var found: [AsyncMatch] = []
      var status: [String: OnlinePlay.Status] = [:]
      for match in try await online.service.loadMatches() {
        let settled = try await online.settle(match)
        found.append(settled)
        status[settled.id] = try await online.status(of: settled)
      }
      onlineMatches = found
      onlineStatus = status
    } catch {
      problem = "Game Center didn’t answer. Try again in a moment."
    }
  }

  func newOnlineMatch(invite: String? = nil) async {
    guard let online else { return }
    do {
      await open(try await online.service.createMatch(invite: invite))
    } catch {
      problem = "Game Center couldn’t start a match. Try again in a moment."
    }
  }

  func open(_ match: AsyncMatch) async {
    guard let online else { return }
    do {
      let duel = try await online.duel(in: match, newSeed: UInt64.random(in: .min ... .max))
      openOnlineMatch = match
      show(duel)
      if duel.isOver { score(duel) }
    } catch DuelRecord.Problem.needsNewerApp {
      problem = "Your rival has a newer version of the game. Update yours to go on."
    } catch {
      problem = "This match couldn’t be opened."
    }
  }

  func resign(_ match: AsyncMatch) async {
    guard let online else { return }
    do {
      _ = try await online.resign(match)
    } catch {
      problem = "Game Center couldn’t end the match. Try again in a moment."
    }
    await refreshOnline()
  }

  func rivalName(in match: AsyncMatch) -> String {
    let rivals = match.names.enumerated().filter {
      match.participants[$0.offset] != GameCenter.localPlayerID
    }
    return rivals.compactMap(\.element).first ?? "A new rival"
  }

  private func send(_ duel: Match) {
    guard let online, let target = openOnlineMatch else { return }
    isSending = true
    Task {
      defer { isSending = false }
      do {
        openOnlineMatch = try await online.send(duel, in: target)
      } catch {
        // The move didn't reach Game Center, so take it back here too.
        problem = "Your move didn’t reach Game Center. Try it again."
        await open(target)
      }
    }
  }
}
