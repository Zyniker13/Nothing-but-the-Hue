import ColorBook
import Testing

@testable import HueCore

private let dealer = Dealer()

private func started(_ seed: UInt64 = 1) throws -> Duel {
  try Duel(board: dealer.board(seed: seed), moves: [.keep(0), .keep(0)])
}

/// A color and a name that are certainly not the side's secret.
private func miss(_ duel: Duel, _ side: Side, skipping: Int = 0) -> (ColorID, NameID) {
  let secret = duel.secret(of: side)!
  let others = duel.board.chips.filter { $0.color != secret.color && $0.name != secret.name }
  return (others[skipping].color, others[skipping].name)
}

private func ask(
  _ duel: inout Duel, _ asker: Side, _ color: ColorCard, _ name: NameCard
) throws {
  let probe = miss(duel, asker.rival)
  try duel.apply(.ask(probe.0, probe.1))
  try duel.apply(.answer(color, name))
}

@Suite struct DealerTests {
  @Test(arguments: 0..<200) func everyTableIsFair(seed: Int) {
    let board = dealer.board(seed: UInt64(seed))
    #expect(board.table.colors.count == 30 && board.table.names.count == 30)
    #expect(Set(board.table.names.map { $0.word.lowercased() }).count == 30)
    #expect(Set(board.table.colors.map(\.point.lightness)).count == 30)
    #expect(Set(board.table.colors.map(\.point.chroma)).count == 30)
    #expect(Set(board.table.colors.map(\.point.hue)).count == 30)
    #expect(board.table.colors.allSatisfy { !$0.point.isNearGray })
    #expect(Set(board.chips.map(\.name)).count == 30)
    #expect(Set(board.deals.flatMap { $0 }).count == 6)
    let words = board.table.names.map { $0.word.lowercased() }
    #expect(words == words.sorted())
  }

  @Test func aChipJoinsAColorToItsOwnName() {
    let board = dealer.board(seed: 5)
    for chip in board.chips {
      let entry = NameBook.ridgway1912.entries.first { $0.name == chip.fullName }!
      #expect(board.table.color(chip.color).srgb == entry.srgb)
      #expect(board.table.name(chip.name).word == entry.root)
    }
  }

  @Test func theSameSeedLaysTheSameTable() {
    #expect(dealer.board(seed: 9) == dealer.board(seed: 9))
    #expect(dealer.board(seed: 9) != dealer.board(seed: 10))
  }

  /// The daily duel and online matches rebuild tables from a seed, so this
  /// table must never change within a version of the book.
  @Test func aKnownSeedKeepsItsTable() {
    let words = dealer.board(seed: 20_261_223).table.names.prefix(4).map(\.word)
    #expect(words == ["Aniline", "Apricot", "Calla", "Chicory"])
  }
}

@Suite struct TruthTests {
  @Test func exactlyOneAnswerIsTrueForEveryPair() {
    let table = dealer.board(seed: 3).table
    for secret in table.colors.map(\.id) {
      for probe in table.colors.map(\.id) where probe != secret {
        for card in ColorCard.allCases {
          let truth = table.truth(card, of: secret, against: probe)
          #expect(table.fits(secret, truth, against: probe))
          #expect(!table.fits(probe, truth, against: probe))
          // The other color would have to say the opposite.
          #expect(table.truth(card, of: probe, against: secret) != truth)
        }
      }
    }
  }

  @Test func pointingAtTheSecretSaysSo() {
    let table = dealer.board(seed: 3).table
    #expect(table.truth(.light, of: ColorID(4), against: ColorID(4)) == .thatOne)
    #expect(table.truth(.kind, of: NameID(4), against: NameID(4)) == .thatOne)
  }
}

@Suite struct DuelTests {
  @Test func aPlayedCardStaysDownUntilTheHandIsEmpty() throws {
    var duel = try started()
    try ask(&duel, .first, .light, .kind)
    try ask(&duel, .second, .bold, .alphabet)
    let probe = miss(duel, .second)
    try duel.apply(.ask(probe.0, probe.1))
    #expect(throws: IllegalMove.cardIsDown) { try duel.apply(.answer(.light, .alphabet)) }
    #expect(throws: IllegalMove.cardIsDown) { try duel.apply(.answer(.bold, .kind)) }
    try duel.apply(.answer(.bold, .alphabet))
    #expect(duel.hands[1].colors == [.hue])
    #expect(duel.hands[1].names == [.kind, .alphabet])
    try ask(&duel, .second, .light, .kind)
    try ask(&duel, .first, .hue, .kind)
    #expect(duel.hands[1].colors == [.light, .bold, .hue])
  }

  @Test func aHitTakesNoCard() throws {
    var duel = try started()
    let secret = duel.secret(of: .second)!
    let other = miss(duel, .second)
    try duel.apply(.ask(secret.color, other.1))
    #expect(throws: IllegalMove.wrongNumberOfCards) { try duel.apply(.answer(.light, .kind)) }
    #expect(throws: IllegalMove.wrongNumberOfCards) { try duel.apply(.answer(nil, nil)) }
    try duel.apply(.answer(nil, .kind))
    #expect(duel.hands[1].colors.count == 3)
    #expect(duel.view(for: .first).rivalCandidates.colors == [secret.color])
  }

  @Test func aWrongCallGivesTheRivalAnExtraQuestion() throws {
    var duel = try started()
    let wrong = miss(duel, .second)
    try duel.apply(.call(wrong.0, wrong.1))
    #expect(duel.phase == .turn(.second) && duel.actionsLeft == 2)
    try ask(&duel, .second, .light, .kind)
    #expect(duel.phase == .turn(.second) && duel.actionsLeft == 1)
    try ask(&duel, .second, .bold, .alphabet)
    #expect(duel.phase == .turn(.first) && duel.actionsLeft == 1)
  }

  @Test func theSecondPlayerGetsTheSameNumberOfTurns() throws {
    var duel = try started()
    let secret = duel.secret(of: .second)!
    try duel.apply(.call(secret.color, secret.name))
    #expect(duel.phase == .turn(.second) && duel.view(for: .second).mustCall)
    #expect(throws: IllegalMove.mustCall) { try duel.apply(.ask(ColorID(0), NameID(0))) }
    let wrong = miss(duel, .first)
    var lost = duel
    try lost.apply(.call(wrong.0, wrong.1))
    #expect(lost.phase == .over(.won(.first)))
    let target = duel.secret(of: .first)!
    try duel.apply(.call(target.color, target.name))
    // Neither had asked anything, so both were equally unsure.
    #expect(duel.phase == .over(.deadHeat))
  }

  @Test func whenBothAreRightTheSurerCallWins() throws {
    var duel = try started()
    try ask(&duel, .first, .light, .alphabet)
    // The second player hits both halves, so knows for certain.
    let target = duel.secret(of: .first)!
    try duel.apply(.ask(target.color, target.name))
    try duel.apply(.answer(nil, nil))
    let secret = duel.secret(of: .second)!
    try duel.apply(.call(secret.color, secret.name))
    try duel.apply(.call(target.color, target.name))
    #expect(duel.phase == .over(.surerCall(.second)))
    #expect(duel.sureness?[.second] == 1)
  }

  @Test func theSecondPlayerWinsOutrightWithTurnsEqual() throws {
    var duel = try started()
    try ask(&duel, .first, .light, .alphabet)
    let target = duel.secret(of: .first)!
    try duel.apply(.call(target.color, target.name))
    #expect(duel.phase == .over(.won(.second)))
    #expect(throws: IllegalMove.notNow) { try duel.apply(.ask(ColorID(0), NameID(0))) }
  }

  @Test func movesOffTheTableAreRefused() throws {
    var duel = try started()
    #expect(throws: IllegalMove.notOnTheTable) { try duel.apply(.ask(ColorID(30), NameID(0))) }
    #expect(throws: IllegalMove.notOnTheTable) { try duel.apply(.call(ColorID(0), NameID(-1))) }
    var fresh = Duel(board: duel.board)
    #expect(throws: IllegalMove.notOnTheTable) { try fresh.apply(.keep(3)) }
  }
}

@Suite struct ViewTests {
  @Test func theRivalsSecretStaysHiddenUntilTheEnd() throws {
    var duel = try started()
    let view = duel.view(for: .first)
    #expect(view.dealt == duel.board.deals[0])
    #expect(view.secret == duel.board.deals[0][0])
    #expect(duel.revealed == nil && duel.sureness == nil)
    // Two duels that differ only in the rival's choice look the same.
    let other = try Duel(board: duel.board, moves: [.keep(0), .keep(1)])
    #expect(other.view(for: .first) == view)
    try ask(&duel, .first, .light, .alphabet)
    let target = duel.secret(of: .first)!
    try duel.apply(.call(target.color, target.name))
    #expect(duel.revealed?[.second] == duel.board.deals[1][0])
  }

  @Test func wrongCallsRuleOutTheirPair() {
    var left = Candidates(colors: [ColorID(1)], names: [NameID(1), NameID(2)])
    left.rule(out: ColorID(1), NameID(2))
    #expect(left.isSolved && left.pairs == 1 && left.names == [NameID(1)])
  }
}

@Suite struct BotTests {
  @Test(arguments: Bot.Skill.allCases, Bot.Skill.allCases)
  func botsFinishDuelsAndNeverLoseTrackOfTheSecret(a: Bot.Skill, b: Bot.Skill) throws {
    for seed in 0..<15 as Range<UInt64> {
      var duel = Duel(board: dealer.board(seed: seed))
      let bots = [Bot(skill: a, seed: seed), Bot(skill: b, seed: seed + 1000)]
      while let mover = duel.mover {
        let move = try #require(bots[mover.rawValue].move(for: duel.view(for: mover)))
        try duel.apply(move)
        for side in Side.allCases {
          guard let secret = duel.secret(of: side.rival) else { continue }
          #expect(duel.view(for: side).rivalCandidates.allows(secret.color, secret.name))
        }
        try #require(duel.moves.count < 120)
      }
      // The moves alone rebuild the duel.
      #expect(try Duel(board: duel.board, moves: duel.moves) == duel)
    }
  }

  @Test func aBotWaitsForItsMove() throws {
    let duel = try started()
    #expect(Bot(skill: .master, seed: 1).move(for: duel.view(for: .second)) == nil)
  }
}
