/// One of the two players. The first player always moves first.
public enum Side: Int, Codable, Sendable, CaseIterable, Hashable {
  case first, second
  public var rival: Side { self == .first ? .second : .first }
}

/// Everything a player can do. A duel is its deal plus its moves, so a saved
/// or shared duel is just a list of these.
public enum Move: Hashable, Codable, Sendable {
  /// Keep one of the three dealt chips as the secret.
  case keep(Int)
  /// Point at a color and a name.
  case ask(ColorID, NameID)
  /// Play a card for each half. A half the asker hit exactly takes no card.
  case answer(ColorCard?, NameCard?)
  /// Call the rival's color and name.
  case call(ColorID, NameID)
}

public enum Phase: Hashable, Sendable {
  case keeping(Side)
  /// The side may ask or call.
  case turn(Side)
  /// The side must answer the last question.
  case answering(Side)
  case over(Outcome)
}

public enum Outcome: Hashable, Sendable {
  /// Only the winner called correctly.
  case won(Side)
  /// Both called correctly on the same number of turns, and the winner had
  /// fewer pairs left to choose from: knowing beats guessing.
  case surerCall(Side)
  /// Both called correctly, and both were equally sure.
  case deadHeat

  public var winner: Side? {
    switch self {
    case .won(let side), .surerCall(let side): side
    case .deadHeat: nil
    }
  }
}

/// One finished step of the duel, as both players saw it.
public enum Event: Hashable, Sendable {
  case answered(asker: Side, color: ColorID, name: NameID, ColorTruth, NameTruth)
  case called(caller: Side, color: ColorID, name: NameID, correct: Bool)
}

public enum IllegalMove: Error, Hashable, Sendable {
  case notNow
  case notOnTheTable
  case cardIsDown
  /// A half that was hit takes no card, and any other half needs one.
  case wrongNumberOfCards
  /// The last move of a final turn has to be a call.
  case mustCall
}

/// The cards a player can still answer with. A played card stays down until
/// its hand is empty, and then the whole hand comes back.
public struct AnswerHand: Hashable, Sendable {
  public private(set) var colors = Set(ColorCard.allCases)
  public private(set) var names = Set(NameCard.allCases)

  public init() {}

  public mutating func play(_ card: ColorCard) {
    colors.remove(card)
    if colors.isEmpty { colors = Set(ColorCard.allCases) }
  }

  public mutating func play(_ card: NameCard) {
    names.remove(card)
    if names.isEmpty { names = Set(NameCard.allCases) }
  }
}

/// The referee. It holds both secrets; players and bots see a `PlayerView`.
public struct Duel: Hashable, Sendable {
  public let board: Board
  public private(set) var phase: Phase = .keeping(.first)
  public private(set) var log: [Event] = []
  public private(set) var moves: [Move] = []
  public private(set) var hands = [AnswerHand(), AnswerHand()]
  /// Questions or calls left in the current turn.
  public private(set) var actionsLeft = 1
  /// The first player has called correctly, so this turn is the second
  /// player's last.
  public private(set) var isFinalTurn = false

  /// How many pairs each player could still believe in when they called
  /// correctly. The rival may see this only when the duel is over.
  private(set) var pairsAtCall: [Int?] = [nil, nil]
  private var kept: [Int?] = [nil, nil]
  private var owed = [0, 0]
  private var question: (ColorID, NameID)? {
    if case .ask(let color, let name)? = moves.last { return (color, name) }
    return nil
  }

  public init(board: Board) { self.board = board }

  public init(board: Board, moves: [Move]) throws {
    self.init(board: board)
    for move in moves { try apply(move) }
  }

  func secret(of side: Side) -> Chip? {
    kept[side.rawValue].map { board.deals[side.rawValue][$0] }
  }

  /// The side that has to move, or `nil` when the duel is over.
  public var mover: Side? {
    switch phase {
    case .keeping(let side), .turn(let side), .answering(let side): side
    case .over: nil
    }
  }

  public mutating func apply(_ move: Move) throws {
    switch (phase, move) {
    case (.keeping(let side), .keep(let index)):
      guard board.deals[side.rawValue].indices.contains(index) else {
        throw IllegalMove.notOnTheTable
      }
      kept[side.rawValue] = index
      phase = side == .first ? .keeping(.second) : .turn(.first)

    case (.turn(let side), .ask(let color, let name)):
      try checkOnTable(color, name)
      if isFinalTurn && actionsLeft == 1 { throw IllegalMove.mustCall }
      phase = .answering(side.rival)

    case (.answering(let side), .answer(let colorCard, let nameCard)):
      try answer(side, colorCard, nameCard)

    case (.turn(let side), .call(let color, let name)):
      try checkOnTable(color, name)
      resolveCall(side, color, name)

    default:
      throw IllegalMove.notNow
    }
    moves.append(move)
  }

  private func checkOnTable(_ color: ColorID, _ name: NameID) throws {
    guard board.table.contains(color), board.table.contains(name) else {
      throw IllegalMove.notOnTheTable
    }
  }

  private mutating func answer(
    _ side: Side, _ colorCard: ColorCard?, _ nameCard: NameCard?
  ) throws {
    guard let secret = secret(of: side), let (color, name) = question else {
      throw IllegalMove.notNow
    }
    guard (colorCard == nil) == (color == secret.color),
      (nameCard == nil) == (name == secret.name)
    else { throw IllegalMove.wrongNumberOfCards }
    let hand = hands[side.rawValue]
    if let colorCard, !hand.colors.contains(colorCard) { throw IllegalMove.cardIsDown }
    if let nameCard, !hand.names.contains(nameCard) { throw IllegalMove.cardIsDown }

    var colorTruth = ColorTruth.thatOne
    var nameTruth = NameTruth.thatOne
    if let colorCard {
      colorTruth = board.table.truth(colorCard, of: secret.color, against: color)
      hands[side.rawValue].play(colorCard)
    }
    if let nameCard {
      nameTruth = board.table.truth(nameCard, of: secret.name, against: name)
      hands[side.rawValue].play(nameCard)
    }
    log.append(.answered(asker: side.rival, color: color, name: name, colorTruth, nameTruth))
    finishAction(of: side.rival)
  }

  private mutating func resolveCall(_ side: Side, _ color: ColorID, _ name: NameID) {
    let pairs = view(for: side).rivalCandidates.pairs
    let secret = secret(of: side.rival)
    let correct = secret?.color == color && secret?.name == name
    log.append(.called(caller: side, color: color, name: name, correct: correct))
    if correct {
      pairsAtCall[side.rawValue] = pairs
      if side == .second {
        phase = .over(isFinalTurn ? photoFinish() : .won(.second))
      } else {
        isFinalTurn = true
        startTurn(of: .second)
      }
    } else {
      if !isFinalTurn { owed[side.rival.rawValue] += 1 }
      finishAction(of: side)
    }
  }

  /// Settles two correct calls on the same number of turns.
  private func photoFinish() -> Outcome {
    guard let first = pairsAtCall[0], let second = pairsAtCall[1], first != second else {
      return .deadHeat
    }
    return .surerCall(first < second ? .first : .second)
  }

  private mutating func finishAction(of side: Side) {
    actionsLeft -= 1
    if actionsLeft > 0 {
      phase = .turn(side)
    } else if isFinalTurn {
      phase = .over(.won(.first))
    } else {
      startTurn(of: side.rival)
    }
  }

  private mutating func startTurn(of side: Side) {
    actionsLeft = 1 + owed[side.rawValue]
    owed[side.rawValue] = 0
    phase = .turn(side)
  }
}
