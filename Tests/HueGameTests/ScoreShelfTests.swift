import Foundation
import Testing

@testable import HueCore
@testable import HueGame

@Suite struct ScoreShelfTests {
  private let day = Day(year: 2026, month: 12, day: 27)

  private func finished(_ mode: Mode, seed: UInt64 = 3) throws -> Match {
    var match = Match(mode: mode, seed: seed)
    try finish(&match)
    return match
  }

  /// What the shared store holds once each device has written its book.
  private func store(_ shelves: ScoreShelf...) -> [String: Data] {
    Dictionary(
      uniqueKeysWithValues: shelves.compactMap { $0.entry(missingFrom: [:]) }.map {
        ($0.key, $0.data)
      })
  }

  @Test func twoDevicesAddUpAndNeitherOverwritesTheOther() throws {
    var phone = ScoreShelf(device: "phone", own: Scorebook())
    var tablet = ScoreShelf(device: "tablet", own: Scorebook())
    let duel = try finished(.bot(.apprentice, human: .first))
    phone.add(duel)
    phone.add(duel)
    tablet.add(duel)
    let shared = store(phone, tablet)
    phone.take(shared)
    tablet.take(shared)
    #expect(phone.all == tablet.all)
    #expect(phone.all.line(for: .apprentice).played == 3)
    #expect(phone.own.line(for: .apprentice).played == 2)
    // Reading the store again changes nothing.
    phone.take(shared)
    #expect(phone.all.line(for: .apprentice).played == 3)
  }

  @Test func aBookIsWrittenOnlyWhenItHasChanged() throws {
    var phone = ScoreShelf(device: "phone", own: Scorebook())
    for skill in Bot.Skill.allCases { phone.add(try finished(.bot(skill, human: .first))) }
    let shared = store(phone)
    for _ in 0..<20 { #expect(phone.entry(missingFrom: shared) == nil) }
    phone.add(try finished(.daily(day)))
    #expect(phone.entry(missingFrom: shared) != nil)
  }

  @Test func anOnlineMatchCountsOnceHoweverManyDevicesOpenIt() throws {
    let record = try finished(.bot(.apprentice, human: .first)).record
    let online = try Match(mode: .online(matchID: "m", local: .second), record: record)
    var phone = ScoreShelf(device: "phone", own: Scorebook())
    var tablet = ScoreShelf(device: "tablet", own: Scorebook())
    phone.add(online)
    tablet.add(online)
    phone.take(store(phone, tablet))
    #expect(phone.all.online.played == 1)
  }

  @Test func aDayPlayedOnOneDeviceIsDoneOnTheOther() throws {
    var phone = ScoreShelf(device: "phone", own: Scorebook())
    var tablet = ScoreShelf(device: "tablet", own: Scorebook())
    phone.add(try finished(.daily(day)))
    tablet.take(store(phone, tablet))
    #expect(tablet.all.daily(on: day) != nil)
    tablet.add(try finished(.daily(day)))
    #expect(tablet.own.daily.isEmpty)
  }

  @Test func devicesOutOfTouchSettleOnTheSameDay() {
    let short = DailyResult(day: day, finish: .won, questions: 4, wrongCalls: 0)
    let long = DailyResult(day: day, finish: .lost, questions: 6, wrongCalls: 1)
    let later = DailyResult(day: day.next, finish: .won, questions: 5, wrongCalls: 0)
    let one = book(short, later)
    let two = book(long)
    let both = Scorebook.combining([one, two])
    #expect(both == Scorebook.combining([two, one]))
    #expect(both.daily == [long, later])
    #expect(both.streak(today: day.next) == 2)
  }

  private func book(_ results: DailyResult...) -> Scorebook {
    struct Saved: Encodable {
      var bots: [String: Scorebook.Line] = [:]
      var online = Scorebook.Line()
      var countedMatches: [String] = []
      var daily: [DailyResult]
      var finishedLesson = false
    }
    let data = try! JSONEncoder().encode(Saved(daily: results))
    return try! JSONDecoder().decode(Scorebook.self, from: data)
  }

  @Test func scoresFromTheFirstVersionAreKept() throws {
    let saved = """
      {"bots":{"master":{"won":2,"lost":1,"deadHeats":0,"best":5}},
      "online":{"won":1,"lost":0,"deadHeats":0,"best":4},
      "countedMatches":["m"],"daily":[],"finishedLesson":true}
      """
    var book = try JSONDecoder().decode(Scorebook.self, from: Data(saved.utf8))
    #expect(book.line(for: .master).played == 3)
    #expect(book.online.played == 1 && book.online.best == 4)
    let record = try finished(.bot(.apprentice, human: .first)).record
    let old = try Match(mode: .online(matchID: "m", local: .second), record: record)
    book.add(old)
    #expect(book.online.played == 1)
    // A match counted by the first version on one device and by this one on
    // another is still one match.
    var other = Scorebook()
    other.add(old)
    #expect(Scorebook.combining([book, other]).online.played == 1)
    book.add(try Match(mode: .online(matchID: "n", local: .second), record: record))
    #expect(book.online.played == 2)
  }

  @Test func aBookThatCannotBeReadIsLeftOut() throws {
    var phone = ScoreShelf(device: "phone", own: Scorebook())
    phone.add(try finished(.bot(.master, human: .first)))
    phone.take(["scores.new": Data("{}".utf8), "other": Data("{}".utf8)])
    #expect(phone.all.line(for: .master).played == 1)
  }
}
