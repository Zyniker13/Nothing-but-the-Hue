import HueCore

/// Who plays each side of a duel on this device.
public enum Mode: Hashable, Codable, Sendable {
  /// One person against a bot.
  case bot(Bot.Skill, human: Side)
  /// The same duel for everyone that day. The person goes first.
  case daily(Day)
  /// Two people sharing this device.
  case passing
  /// The guided first duel.
  case lesson
  /// A Game Center match.
  case online(matchID: String, local: Side)
}

/// A duel being played on this device, together with who is playing it.
public struct Match: Hashable, Codable, Sendable {
  public let mode: Mode
  public private(set) var record: DuelRecord
  public private(set) var duel: Duel

  public init(mode: Mode, seed: UInt64) {
    self.mode = mode
    let seed =
      switch mode {
      case .daily(let day): DailyDuel(day: day).seed
      case .lesson: Lesson.seed
      default: seed
      }
    record = DuelRecord(seed: seed)
    duel = Duel(board: Dealer.standard.board(seed: seed))
  }

  /// Picks a duel up from a record, such as one an online opponent sent.
  public init(mode: Mode, record: DuelRecord) throws(DuelRecord.Problem) {
    self.mode = mode
    self.record = record
    duel = try record.replay()
  }

  public mutating func play(_ move: Move) throws {
    try duel.apply(move)
    record.append(move)
  }

  /// The one person on this device, or `nil` when two people share it.
  public var localSide: Side? {
    switch mode {
    case .bot(_, let human): human
    case .daily, .lesson: .first
    case .passing: nil
    case .online(_, let local): local
    }
  }

  /// The bot whose move it is, if it is a bot's move.
  public var botToMove: Bot? {
    guard let mover = duel.mover, let localSide, mover != localSide else { return nil }
    return bot
  }

  private var bot: Bot? {
    switch mode {
    case .bot(let skill, _): Bot(skill: skill, seed: record.seed &+ 0x4855_4500)
    case .daily(let day): DailyDuel(day: day).bot
    case .lesson: Bot(skill: .apprentice, seed: Lesson.seed)
    case .passing, .online: nil
    }
  }

  /// The bot's next move, or `nil` when a person moves next.
  public func botMove() -> Move? {
    guard let bot = botToMove, let mover = duel.mover else { return nil }
    return bot.move(for: duel.view(for: mover))
  }

  /// The side whose view belongs on screen now.
  public var viewer: Side { localSide ?? duel.mover ?? .first }

  public var view: PlayerView { duel.view(for: viewer) }

  public var isOver: Bool { duel.mover == nil }

  // A saved match is its mode and its record. The duel is always replayed.
  private enum CodingKeys: String, CodingKey { case mode, record }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      mode: container.decode(Mode.self, forKey: .mode),
      record: container.decode(DuelRecord.self, forKey: .record))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(mode, forKey: .mode)
    try container.encode(record, forKey: .record)
  }
}
