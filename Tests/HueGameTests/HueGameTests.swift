import ColorBook
import Foundation
import Testing

@testable import HueCore
@testable import HueGame

/// Plays a match to its end, with a bot standing in for any person.
private func finish(_ match: inout Match) throws {
  let stand = Bot(skill: .journeyman, seed: 7)
  while let mover = match.duel.mover {
    let move = match.botMove() ?? stand.move(for: match.duel.view(for: mover))
    try match.play(#require(move))
  }
}

@Suite struct WordingTests {
  @Test func everyKindReadsWellAsAnOrigin() {
    #expect(Wording.origin(.plant) == "Named after a plant")
    #expect(Wording.origin(.chemist) == "A name from the chemist")
    for kind in Kind.allCases { #expect(!Wording.origin(kind).contains("after from")) }
  }

  @Test func namesArePrintedWithCurlyApostrophes() {
    let face = NameFace(id: NameID(0), word: "Hay's", kind: .person)
    #expect(face.printed == "Hay’s")
    let chip = Chip(color: ColorID(0), name: NameID(0), fullName: "Hay's Lilac")
    #expect(chip.printedName == "Hay’s Lilac")
  }

  @Test func hueSentencesNameTheHalfTheColorLiesIn() {
    let table = Dealer.standard.board(seed: 2).table
    for probe in table.colors {
      for other in table.colors where other.id != probe.id {
        guard case .hue(let rising) = table.truth(.hue, of: other.id, against: probe.id) else {
          Issue.record("not a hue answer")
          continue
        }
        let middle = probe.point.hue + (rising ? 9_000 : -9_000)
        let away = abs((other.point.hue - middle + 90_000) % 36_000 - 18_000)
        #expect(away < 9_000)
      }
      #expect(Wording.way(from: probe, rising: true) != Wording.way(from: probe, rising: false))
    }
  }

  @Test func theLatestAnswerIsTheOneToThisPlayer() throws {
    var match = Match(mode: .passing, seed: 8)
    for move in [Move.keep(0), .keep(1)] { try match.play(move) }
    #expect(Wording.latestAnswer(to: match.view) == nil)
    let secret = try #require(match.duel.view(for: .second).secret)
    try match.play(.ask(secret.color, secret.name))
    try match.play(.answer(nil, nil))
    #expect(
      Wording.latestAnswer(to: match.duel.view(for: .first))
        == "That is my color. That is my name.")
    #expect(Wording.latestAnswer(to: match.duel.view(for: .second)) == nil)
  }

  @Test func everyKindHasWords() {
    for kind in Kind.allCases {
      let face = NameFace(id: NameID(0), word: "X", kind: kind)
      #expect(Wording.sentence(.kind(true), against: face).hasPrefix("Mine is also "))
      #expect(!Wording.heading(kind).isEmpty)
    }
  }
}

@Suite struct OrderingTests {
  @Test func everyOrderShowsEveryItemOnce() {
    let table = Dealer.standard.board(seed: 4).table
    for order in ColorOrder.allCases {
      #expect(Set(order.arrange(table.colors)) == Set(table.colors))
      #expect(order.arrange(table.colors).count == 30)
    }
    for order in NameOrder.allCases {
      #expect(Set(order.arrange(table.names).flatMap(\.names)) == Set(table.names))
    }
    let light = ColorOrder.light.arrange(table.colors).map(\.point.lightness)
    #expect(light == light.sorted(by: >))
  }
}

@Suite struct RecordTests {
  @Test func aSavedMatchComesBackTheSame() throws {
    var match = Match(mode: .bot(.master, human: .second), seed: 44)
    for _ in 0..<6 {
      let mover = try #require(match.duel.mover)
      let move =
        match.botMove() ?? Bot(skill: .apprentice, seed: 1).move(for: match.duel.view(for: mover))
      try match.play(#require(move))
    }
    let data = try JSONEncoder().encode(match)
    #expect(try JSONDecoder().decode(Match.self, from: data) == match)
  }

  @Test func aDamagedRecordIsRefused() throws {
    #expect(throws: DuelRecord.Problem.damaged) { try DuelRecord(data: Data("{}".utf8)) }
    var record = DuelRecord(seed: 1)
    record.append(.call(ColorID(0), NameID(0)))
    #expect(throws: DuelRecord.Problem.damaged) { try record.replay() }
  }

  @Test func aRecordWithNewerRulesAsksForAnUpdate() throws {
    let newer = String(decoding: DuelRecord(seed: 1).encoded(), as: UTF8.self)
      .replacing("\"rules\":1", with: "\"rules\":2")
    let record = try DuelRecord(data: Data(newer.utf8))
    #expect(throws: DuelRecord.Problem.needsNewerApp) { try record.replay() }
  }
}

@Suite struct DailyTests {
  @Test func everyoneGetsTheSameDuel() {
    let day = Day(year: 2026, month: 12, day: 23)
    let one = Match(mode: .daily(day), seed: 1)
    let two = Match(mode: .daily(day), seed: 2)
    #expect(one == two)
    #expect(one != Match(mode: .daily(day.next), seed: 1))
  }

  @Test func daysFollowTheCalendar() {
    #expect(Day(year: 2026, month: 12, day: 31).next == Day(year: 2027, month: 1, day: 1))
    #expect(Day(year: 2028, month: 2, day: 28).next.code == "2028-02-29")
  }

  @Test func theDayIsTheOneWhereThePlayerIs() {
    let late = Date(timeIntervalSince1970: 1_798_006_400)  // 06:13 UTC on December 23, 2026
    #expect(Day(late, in: TimeZone(identifier: "UTC")!).code == "2026-12-23")
    #expect(Day(late, in: TimeZone(identifier: "America/Los_Angeles")!).code == "2026-12-22")
  }

  @Test func theSharedLineGivesNothingAway() {
    let day = Day(year: 2026, month: 1, day: 5)
    #expect(
      DailyResult(day: day, finish: .won, questions: 5, wrongCalls: 1).shareText
        == "Nothing but the Hue, 2026-01-05: Won after 5 questions and 1 wrong call")
    #expect(
      DailyResult(day: day, finish: .deadHeat, questions: 1, wrongCalls: 0).shareText
        == "Nothing but the Hue, 2026-01-05: Dead heat after 1 question")
  }
}

@Suite struct ScorebookTests {
  @Test func eachKindOfDuelCountsOnce() throws {
    var book = Scorebook()
    var bot = Match(mode: .bot(.apprentice, human: .first), seed: 3)
    book.add(bot)
    #expect(book.line(for: .apprentice).played == 0)
    try finish(&bot)
    book.add(bot)
    #expect(book.line(for: .apprentice).played == 1)

    var passing = Match(mode: .passing, seed: 3)
    try finish(&passing)
    book.add(passing)
    #expect(book.online.played == 0 && book.bots.count == 1)

    // Opening a finished online match again doesn't count it again.
    let online = try Match(mode: .online(matchID: "m", local: .second), record: bot.record)
    book.add(online)
    book.add(online)
    #expect(book.online.played == 1)

    let day = Day(year: 2026, month: 12, day: 31)
    for today in [day, day, day.next] {
      var daily = Match(mode: .daily(today), seed: 0)
      try finish(&daily)
      book.add(daily)
    }
    #expect(book.daily.count == 2)
    #expect(book.streak(today: day.next) == 2)
    #expect(book.streak(today: day.next.next) == 2)
    #expect(book.streak(today: day.next.next.next) == 0)
  }
}

@Suite struct LessonTests {
  @Test func thereIsAdviceAtEveryMoveOfThePlayers() throws {
    var match = Match(mode: .lesson, seed: 0)
    let stand = Bot(skill: .journeyman, seed: 3)
    var titles: Set<String> = []
    while match.duel.mover != nil {
      if let move = match.botMove() {
        try match.play(move)
      } else {
        titles.insert(try #require(Lesson.advice(for: match.view, pointing: .init())).title)
        try match.play(#require(stand.move(for: match.view)))
      }
    }
    #expect(Lesson.advice(for: match.view, pointing: .init()) != nil)
    #expect(titles.isSuperset(of: ["Keep a secret", "Point at a color", "Answer truthfully"]))
    var book = Scorebook()
    book.add(match)
    #expect(book.finishedLesson)
  }
}

@Suite struct OnlineTests {
  @Test func twoAccountsPlayADuelToTheEnd() async throws {
    let server = FakeTurnBasedServer()
    let desks = ["ann", "bob"].map { OnlinePlay(service: server.account($0)) }
    let made = try await desks[0].service.createMatch(invite: "bob")
    #expect(try await desks[0].status(of: made) == .yourMove)
    let stand = Bot(skill: .journeyman, seed: 5)
    var seat = 0
    for _ in 0..<200 {
      let match = try #require(try await desks[seat].service.loadMatches().first)
      if case .ended = match.status { break }
      var duel = try await desks[seat].duel(in: match, newSeed: 77)
      #expect(duel.localSide?.rawValue == seat)
      try duel.play(#require(stand.move(for: duel.view)))
      let sent = try await desks[seat].send(duel, in: match)
      seat = sent.currentSeat
    }
    let ended = try #require(try await desks[1].service.loadMatches().first)
    let duel = try await desks[1].duel(in: ended, newSeed: 0)
    guard case .over(let outcome) = duel.duel.phase else {
      Issue.record("the duel never ended")
      return
    }
    #expect(ended.status == .ended(winner: outcome.winner?.rawValue))
    #expect(duel.record.seed == 77)
    #expect(try await desks[1].status(of: ended) == .finished)
  }

  @Test func walkingOutGivesTheRivalTheDuel() async throws {
    let server = FakeTurnBasedServer()
    let ann = OnlinePlay(service: server.account("ann"))
    let bob = OnlinePlay(service: server.account("bob"))
    let match = try await ann.service.createMatch(invite: "bob")
    var duel = try await ann.duel(in: match, newSeed: 1)
    try duel.play(.keep(0))
    let sent = try await ann.send(duel, in: match)
    let left = try await ann.resign(sent)
    #expect(try await ann.status(of: left) == .resigned(bySelf: true))
    #expect(try await bob.status(of: left) == .resigned(bySelf: false))
    #expect(try await bob.settle(left).status == .ended(winner: 1))
  }
}

@Suite struct ForecastTests {
  @Test func everyForecastComesTrue() throws {
    var match = Match(mode: .bot(.master, human: .first), seed: 12)
    try match.play(.keep(0))
    try match.play(#require(match.botMove()))
    let color = match.view.table.colors[4]
    let name = match.view.table.names[9]
    let colorForecast = match.view.forecast(for: color.id)
    let nameForecast = match.view.forecast(for: name.id)
    #expect(colorForecast.allSatisfy { $0.isUp && $0.results.count == 2 })
    try match.play(.ask(color.id, name.id))
    try match.play(#require(match.botMove()))
    let left = match.view.rivalCandidates
    #expect(
      left.colors.count == 1
        || colorForecast.contains { $0.results.contains { $0.left == left.colors.count } })
    #expect(
      left.names.count == 1
        || nameForecast.contains { $0.results.contains { $0.left == left.names.count } })
  }

  @Test func aReplyTellsWhatTheOnlookerWillKnow() throws {
    var match = Match(mode: .passing, seed: 8)
    try match.play(.keep(0))
    try match.play(.keep(1))
    let secret = try #require(match.duel.view(for: .second).secret)
    let color = try #require(match.view.table.colors.first { $0.id != secret.color })
    try match.play(.ask(color.id, secret.name))
    #expect(match.view.reply(with: .kind) == nil)
    let reply = try #require(match.view.reply(with: .bold))
    try match.play(.answer(.bold, nil))
    #expect(match.duel.view(for: .second).ownExposure.colors.count == reply.left)
  }
}
