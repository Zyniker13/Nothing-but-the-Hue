import HueCore

/// Results from the duels played on one device, or from several put together.
public struct Scorebook: Codable, Hashable, Sendable {
  public struct Line: Codable, Hashable, Sendable {
    public var won = 0
    public var lost = 0
    public var deadHeats = 0
    /// The fewest questions in a duel the player won.
    public var best: Int?
    public init() {}
    public var played: Int { won + lost + deadHeats }

    static func + (a: Line, b: Line) -> Line {
      var sum = Line()
      sum.won = a.won + b.won
      sum.lost = a.lost + b.lost
      sum.deadHeats = a.deadHeats + b.deadHeats
      sum.best = [a.best, b.best].compactMap(\.self).min()
      return sum
    }
  }

  /// One online match, for the player whose book this is.
  private struct OnlineResult: Codable, Hashable {
    var finish: Finish
    var questions: Int
  }

  public private(set) var bots: [String: Line] = [:]
  /// Online matches by their ID, because a finished one can be opened again,
  /// and on another device too.
  private var onlineResults: [String: OnlineResult]?
  /// Version 0.1.0 kept only the sum of the online matches, and their IDs.
  private var earlierOnline = Line()
  private var earlierMatches: Set<String> = []
  public private(set) var daily: [DailyResult] = []
  public var finishedLesson = false

  public init() {}

  private enum CodingKeys: String, CodingKey {
    case bots, onlineResults, daily, finishedLesson
    case earlierOnline = "online"
    case earlierMatches = "countedMatches"
  }

  public var online: Line {
    var line = earlierOnline
    for result in (onlineResults ?? [:]).values {
      Self.mark(&line, result.finish, result.questions)
    }
    return line
  }

  private func hasCounted(_ matchID: String) -> Bool {
    earlierMatches.contains(matchID) || onlineResults?[matchID] != nil
  }

  public func line(for skill: Bot.Skill) -> Line { bots[skill.rawValue] ?? Line() }

  public func daily(on day: Day) -> DailyResult? { daily.first { $0.day == day } }

  /// Records a finished duel. A duel shared on one device has no owner, so it
  /// isn't scored, and only the first try at a daily duel counts. `known`
  /// holds what the player's other devices have already counted.
  public mutating func add(_ match: Match, known: Scorebook = Scorebook()) {
    guard case .over(let outcome) = match.duel.phase, let side = match.localSide else { return }
    let finish = Finish(outcome, for: side)
    let questions = match.duel.tally(for: side).questions
    switch match.mode {
    case .bot(let skill, _):
      Self.mark(&bots[skill.rawValue, default: Line()], finish, questions)
    case .online(let matchID, _):
      guard !hasCounted(matchID), !known.hasCounted(matchID) else { return }
      onlineResults = onlineResults ?? [:]
      onlineResults?[matchID] = OnlineResult(finish: finish, questions: questions)
    case .daily(let day):
      guard daily(on: day) == nil, known.daily(on: day) == nil,
        let result = DailyResult(day: day, duel: match.duel, side: side)
      else { return }
      daily.append(result)
    case .lesson:
      finishedLesson = true
    case .passing:
      break
    }
  }

  /// The books of all of a player's devices as one. The order doesn't matter.
  public static func combining(_ books: [Scorebook]) -> Scorebook {
    var sum = Scorebook()
    var results: [String: OnlineResult] = [:]
    var days: [Day: DailyResult] = [:]
    for book in books {
      sum.bots.merge(book.bots, uniquingKeysWith: +)
      sum.earlierOnline = sum.earlierOnline + book.earlierOnline
      sum.earlierMatches.formUnion(book.earlierMatches)
      results.merge(book.onlineResults ?? [:]) { one, _ in one }
      // A day can be played twice only while the devices are out of touch.
      // Every device then has to settle on the same result.
      days.merge(book.daily.map { ($0.day, $0) }) { $0.settlingOrder < $1.settlingOrder ? $0 : $1 }
      sum.finishedLesson = sum.finishedLesson || book.finishedLesson
    }
    sum.onlineResults = results.filter { !sum.earlierMatches.contains($0.key) }
    sum.daily = days.values.sorted { $0.day < $1.day }
    return sum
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

  private static func mark(_ line: inout Line, _ finish: Finish, _ questions: Int) {
    switch finish {
    case .won:
      line.won += 1
      line.best = min(line.best ?? questions, questions)
    case .lost: line.lost += 1
    case .deadHeat: line.deadHeats += 1
    }
  }
}

extension DailyResult {
  /// The longer try wins, so playing again can't improve a day.
  fileprivate var settlingOrder: (Int, Int, String) { (-questions, -wrongCalls, finish.rawValue) }
}
