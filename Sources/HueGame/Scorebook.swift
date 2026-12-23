import HueCore

/// Results kept on this device.
public struct Scorebook: Codable, Hashable, Sendable {
  public struct Line: Codable, Hashable, Sendable {
    public var won = 0
    public var lost = 0
    public var deadHeats = 0
    /// The fewest questions in a duel the player won.
    public var best: Int?
    public init() {}
    public var played: Int { won + lost + deadHeats }
  }

  public private(set) var bots: [String: Line] = [:]
  public private(set) var online = Line()
  /// Online matches already counted. A finished one can be opened again.
  private var countedMatches: Set<String> = []
  public private(set) var daily: [DailyResult] = []
  public var finishedLesson = false

  public init() {}

  public func line(for skill: Bot.Skill) -> Line { bots[skill.rawValue] ?? Line() }

  public func daily(on day: Day) -> DailyResult? { daily.first { $0.day == day } }

  /// Records a finished duel. A duel shared on one device has no owner, so it
  /// isn't scored, and only the first try at a daily duel counts.
  public mutating func add(_ match: Match) {
    guard case .over(let outcome) = match.duel.phase, let side = match.localSide else { return }
    let questions = match.duel.tally(for: side).questions
    switch match.mode {
    case .bot(let skill, _):
      Self.mark(&bots[skill.rawValue, default: Line()], outcome, side, questions)
    case .online(let matchID, _):
      guard countedMatches.insert(matchID).inserted else { return }
      Self.mark(&online, outcome, side, questions)
    case .daily(let day):
      guard daily(on: day) == nil,
        let result = DailyResult(day: day, duel: match.duel, side: side)
      else { return }
      daily.append(result)
    case .lesson:
      finishedLesson = true
    case .passing:
      break
    }
  }

  /// Days in a row, up to today or yesterday, on which the daily duel was
  /// played to the end.
  public func streak(today: Day) -> Int {
    var run = 0
    var last: Day?
    for day in daily.map(\.day).sorted() where day <= today {
      run = last?.next == day ? run + 1 : 1
      last = day
    }
    return last == today || last?.next == today ? run : 0
  }

  private static func mark(
    _ line: inout Line, _ outcome: Outcome, _ side: Side, _ questions: Int
  ) {
    switch outcome.winner {
    case side:
      line.won += 1
      line.best = min(line.best ?? questions, questions)
    case nil: line.deadHeats += 1
    default: line.lost += 1
    }
  }
}
