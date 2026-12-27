import Foundation
import HueCore

/// A calendar day where the player is.
public struct Day: Hashable, Codable, Sendable, Comparable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init(year: Int, month: Int, day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }

  public init(_ date: Date, in zone: TimeZone) {
    let parts = Self.calendar(zone).dateComponents([.year, .month, .day], from: date)
    self.init(year: parts.year!, month: parts.month!, day: parts.day!)
  }

  public static func < (a: Day, b: Day) -> Bool {
    (a.year, a.month, a.day) < (b.year, b.month, b.day)
  }

  /// `2026-12-23`.
  public var code: String {
    func two(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }
    return "\(year)-\(two(month))-\(two(day))"
  }

  public var next: Day {
    let zone = TimeZone(identifier: "UTC")!
    let calendar = Self.calendar(zone)
    let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    return Day(calendar.date(byAdding: .day, value: 1, to: noon)!, in: zone)
  }

  private static func calendar(_ zone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar
  }
}

/// The daily duel: one table, one bot, and one hidden color for everyone.
public struct DailyDuel: Hashable, Sendable {
  public let day: Day

  public init(day: Day) { self.day = day }

  public var seed: UInt64 { UInt64(day.year * 10_000 + day.month * 100 + day.day) }

  /// Everyone meets the same bot, and it is always the best one.
  public var bot: Bot { Bot(skill: .master, seed: seed &+ 0x4855_4500) }
}

/// How a duel ended for one of its players.
public enum Finish: String, Codable, Sendable {
  case won, lost, deadHeat

  init(_ outcome: Outcome, for side: Side) {
    self = outcome.winner.map { $0 == side ? .won : .lost } ?? .deadHeat
  }
}

/// How a daily duel went, short enough to send to a friend, and without
/// giving anything away.
public struct DailyResult: Hashable, Codable, Sendable {
  public let day: Day
  public let finish: Finish
  public let questions: Int
  public let wrongCalls: Int

  public init(day: Day, finish: Finish, questions: Int, wrongCalls: Int) {
    self.day = day
    self.finish = finish
    self.questions = questions
    self.wrongCalls = wrongCalls
  }

  public init?(day: Day, duel: Duel, side: Side) {
    guard case .over(let outcome) = duel.phase else { return nil }
    let tally = duel.tally(for: side)
    self.init(
      day: day, finish: Finish(outcome, for: side), questions: tally.questions,
      wrongCalls: tally.wrongCalls)
  }

  public var shareText: String {
    let end =
      switch finish {
      case .won: "Won"
      case .lost: "Lost"
      case .deadHeat: "Dead heat"
      }
    var text =
      "Nothing but the Hue, \(day.code): \(end) after \(Wording.count(questions, "question", "questions"))"
    if wrongCalls > 0 { text += " and \(Wording.count(wrongCalls, "wrong call", "wrong calls"))" }
    return text
  }
}

extension Duel {
  public func tally(for side: Side) -> (questions: Int, wrongCalls: Int) {
    var questions = 0
    var wrongCalls = 0
    for event in log {
      switch event {
      case .answered(side, _, _, _, _): questions += 1
      case .called(side, _, _, false): wrongCalls += 1
      default: break
      }
    }
    return (questions, wrongCalls)
  }
}
