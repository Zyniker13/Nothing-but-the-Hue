/// The duel as one player may see it. Bots and screens are given this and
/// never the referee, so neither can use the rival's secret.
public struct PlayerView: Hashable, Sendable {
  public let side: Side
  public let table: Table
  public let phase: Phase
  public let log: [Event]
  /// The three chips this player was dealt.
  public let dealt: [Chip]
  /// Which of them this player kept, once chosen.
  public let secret: Chip?
  public let hand: AnswerHand
  public let rivalHand: AnswerHand
  public let actionsLeft: Int
  public let isFinalTurn: Bool
  /// The question this player has to answer, if there is one.
  public let question: Question?

  public struct Question: Hashable, Sendable {
    public let color: ColorID
    public let name: NameID
    public init(color: ColorID, name: NameID) {
      self.color = color
      self.name = name
    }
  }

  public var isMyMove: Bool {
    switch phase {
    case .keeping(let mover), .turn(let mover), .answering(let mover): mover == side
    case .over: false
    }
  }

  /// This turn's next move has to be a call.
  public var mustCall: Bool { isFinalTurn && actionsLeft == 1 }
}

extension Duel {
  public func view(for side: Side) -> PlayerView {
    var pending: PlayerView.Question?
    if case .answering(side) = phase, case .ask(let color, let name)? = moves.last {
      pending = .init(color: color, name: name)
    }
    return PlayerView(
      side: side, table: board.table, phase: phase, log: log,
      dealt: board.deals[side.rawValue], secret: secret(of: side),
      hand: hands[side.rawValue], rivalHand: hands[side.rival.rawValue],
      actionsLeft: actionsLeft, isFinalTurn: isFinalTurn, question: pending)
  }

  /// Both secrets, once there is nothing left to hide.
  public var revealed: [Side: Chip]? {
    guard case .over = phase, let first = secret(of: .first), let second = secret(of: .second)
    else { return nil }
    return [.first: first, .second: second]
  }

  /// How many pairs each correct caller still had to choose from, once the
  /// duel is over.
  public var sureness: [Side: Int]? {
    guard case .over = phase else { return nil }
    var found: [Side: Int] = [:]
    for side in Side.allCases { found[side] = pairsAtCall[side.rawValue] }
    return found
  }
}
