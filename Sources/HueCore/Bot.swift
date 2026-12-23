import ColorBook

/// A computer opponent. It sees a `PlayerView`, like a person does.
public struct Bot: Hashable, Sendable {
  public enum Skill: String, Codable, Sendable, CaseIterable, Hashable {
    /// Points at anything still possible, answers with any card, and calls
    /// too early.
    case apprentice
    /// Asks questions that split the table well, but answers with any card.
    case journeyman
    /// Also reckons with the cards that are down on both sides, gives away as
    /// little as it can, and hides the chip that is hardest to find.
    case master
  }

  public let skill: Skill
  private let seed: UInt64

  public init(skill: Skill, seed: UInt64) {
    self.skill = skill
    self.seed = seed
  }

  /// The bot's move, or `nil` when it isn't the bot's move. The same view and
  /// seed always give the same move.
  public func move(for view: PlayerView) -> Move? {
    guard view.isMyMove else { return nil }
    var random = SeededRNG(
      seed: SeededRNG.dealSeed(sessionSeed: seed, index: UInt64(view.log.count * 4 + view.stage)))
    switch view.phase {
    case .keeping: return .keep(keep(view, &random))
    case .answering: return answer(view, &random)
    case .turn: return turn(view, &random)
    case .over: return nil
    }
  }

  // MARK: Keeping a secret

  private func keep(_ view: PlayerView, _ random: inout SeededRNG) -> Int {
    guard skill == .master else { return random.below(view.dealt.count) }
    let order = random.shuffled(Array(view.dealt.indices))
    let lengths = order.map { index in
      let chip = view.dealt[index]
      return Search.questionsToFind(color: chip.color, on: view.table)
        + Search.questionsToFind(name: chip.name, on: view.table)
    }
    return order[lengths.indices.max { lengths[$0] < lengths[$1] }!]
  }

  // MARK: Asking and calling

  private func turn(_ view: PlayerView, _ random: inout SeededRNG) -> Move {
    let candidates = view.rivalCandidates
    let colors = random.shuffled(candidates.colors.sorted())
    let names = random.shuffled(candidates.names.sorted())
    if view.mustCall || candidates.pairs <= boldness(view) {
      for color in colors {
        for name in names where candidates.allows(color, name) { return .call(color, name) }
      }
    }
    if skill == .apprentice { return .ask(colors[0], names[0]) }
    let everyColor = random.shuffled(view.table.colors.map(\.id))
    let everyName = random.shuffled(view.table.names.map(\.id))
    return .ask(
      everyColor.cheapest { colorCost($0, candidates.colors, view) },
      everyName.cheapest { nameCost($0, candidates.names, view) })
  }

  /// A master counts on the rival playing the worst card still in hand. A
  /// journeyman forgets which cards are down and hopes for an average one.
  private func colorCost(_ probe: ColorID, _ left: Set<ColorID>, _ view: PlayerView) -> Int {
    if skill == .master { return Search.cost(probe, left, view.rivalHand.colors, view.table) }
    return ColorCard.allCases.reduce(0) { $0 + Search.cost(probe, left, [$1], view.table) }
  }

  private func nameCost(_ probe: NameID, _ left: Set<NameID>, _ view: PlayerView) -> Int {
    if skill == .master { return Search.cost(probe, left, view.rivalHand.names, view.table) }
    return NameCard.allCases.reduce(0) { $0 + Search.cost(probe, left, [$1], view.table) }
  }

  /// How many pairs may be left for the bot to risk a call.
  private func boldness(_ view: PlayerView) -> Int {
    switch skill {
    case .apprentice: 3
    case .journeyman: 1
    // When the rival is about to call, the second player may as well gamble.
    // The first player may not: the rival's surer call would still win.
    case .master: view.side == .second && view.ownExposure.pairs <= 1 ? 3 : 1
    }
  }

  // MARK: Answering

  private func answer(_ view: PlayerView, _ random: inout SeededRNG) -> Move? {
    guard let question = view.question, let secret = view.secret else { return nil }
    let exposure = view.ownExposure
    var colorCard: ColorCard?
    var nameCard: NameCard?
    if question.color != secret.color {
      let cards = random.shuffled(ColorCard.allCases.filter(view.hand.colors.contains))
      colorCard = cards.max { a, b in
        worth(a, question.color, secret.color, exposure.colors, view)
          < worth(b, question.color, secret.color, exposure.colors, view)
      }
    }
    if question.name != secret.name {
      let cards = random.shuffled(NameCard.allCases.filter(view.hand.names.contains))
      nameCard = cards.max { a, b in
        worth(a, question.name, secret.name, exposure.names, view)
          < worth(b, question.name, secret.name, exposure.names, view)
      }
    }
    return .answer(colorCard, nameCard)
  }

  /// How well hidden the secret stays after playing `card`. Higher is better.
  private func worth(
    _ card: ColorCard, _ probe: ColorID, _ secret: ColorID, _ left: Set<ColorID>,
    _ view: PlayerView
  ) -> Int {
    guard skill == .master else { return 0 }
    let truth = view.table.truth(card, of: secret, against: probe)
    let after = left.filter { view.table.fits($0, truth, against: probe) }
    guard after.count > 1 else { return after.count * 1000 }
    var hand = view.hand
    hand.play(card)
    return view.table.colors.map { Search.cost($0.id, after, hand.colors, view.table) }.min()!
  }

  private func worth(
    _ card: NameCard, _ probe: NameID, _ secret: NameID, _ left: Set<NameID>, _ view: PlayerView
  ) -> Int {
    guard skill == .master else { return 0 }
    let truth = view.table.truth(card, of: secret, against: probe)
    let after = left.filter { view.table.fits($0, truth, against: probe) }
    guard after.count > 1 else { return after.count * 1000 }
    var hand = view.hand
    hand.play(card)
    return view.table.names.map { Search.cost($0.id, after, hand.names, view.table) }.min()!
  }
}

extension PlayerView {
  /// Tells apart the moves a bot makes between two log entries.
  fileprivate var stage: Int {
    switch phase {
    case .keeping: 0
    case .turn: 1
    case .answering: 2
    case .over: 3
    }
  }
}

extension Array {
  /// The first element with the lowest cost. Works each cost out once.
  func cheapest(_ cost: (Element) -> Int) -> Element {
    let costs = map(cost)
    return self[costs.indices.min { costs[$0] < costs[$1] }!]
  }
}

/// The arithmetic behind good questions.
enum Search {
  /// A thousand times the average number of colors left after pointing at
  /// `probe`, when the rival answers with whichever card gives away least.
  static func cost(
    _ probe: ColorID, _ left: Set<ColorID>, _ hand: Set<ColorCard>, _ table: Table
  ) -> Int {
    cost(left, hand) { table.truth($0, of: $1, against: probe) }
  }

  static func cost(
    _ probe: NameID, _ left: Set<NameID>, _ hand: Set<NameCard>, _ table: Table
  ) -> Int {
    cost(left, hand) { table.truth($0, of: $1, against: probe) }
  }

  private static func cost<Item: Hashable, Card: Hashable, Truth: Hashable>(
    _ left: Set<Item>, _ hand: Set<Card>, _ truth: (Card, Item) -> Truth
  ) -> Int {
    guard !left.isEmpty else { return 0 }
    var sizes: [Truth: Int] = [:]
    for card in hand { for item in left { sizes[truth(card, item), default: 0] += 1 } }
    let total = left.reduce(0) { sum, item in
      sum + hand.map { sizes[truth($0, item)]! }.max()!
    }
    return total * 1000 / left.count
  }

  /// How many questions a careful asker needs to find this color when the
  /// answers give away as little as they can.
  static func questionsToFind(color secret: ColorID, on table: Table) -> Int {
    var left = Set(table.colors.map(\.id))
    var hand = AnswerHand()
    var count = 0
    while left.count > 1 {
      count += 1
      let probe = table.colors.map(\.id).cheapest { cost($0, left, hand.colors, table) }
      if probe == secret { return count }
      let options = ColorCard.allCases.filter(hand.colors.contains).map { card in
        let truth = table.truth(card, of: secret, against: probe)
        return (card, left.filter { table.fits($0, truth, against: probe) })
      }
      let best = options.max { $0.1.count < $1.1.count }!
      left = best.1
      hand.play(best.0)
    }
    return count
  }

  static func questionsToFind(name secret: NameID, on table: Table) -> Int {
    var left = Set(table.names.map(\.id))
    var hand = AnswerHand()
    var count = 0
    while left.count > 1 {
      count += 1
      let probe = table.names.map(\.id).cheapest { cost($0, left, hand.names, table) }
      if probe == secret { return count }
      let options = NameCard.allCases.filter(hand.names.contains).map { card in
        let truth = table.truth(card, of: secret, against: probe)
        return (card, left.filter { table.fits($0, truth, against: probe) })
      }
      let best = options.max { $0.1.count < $1.1.count }!
      left = best.1
      hand.play(best.0)
    }
    return count
  }
}
