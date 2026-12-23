import HueCore

/// The guided first duel. It is a real duel against the gentlest bot, and the
/// advice follows what is on the table, so the player can't fall out of step.
public enum Lesson {
  public static let seed: UInt64 = 1912

  /// What the player has pointed at but not yet asked or called.
  public struct Pointing: Hashable, Sendable {
    public var color: ColorID?
    public var name: NameID?
    public init(color: ColorID? = nil, name: NameID? = nil) {
      self.color = color
      self.name = name
    }
  }

  public struct Advice: Hashable, Sendable {
    public let title: String
    public let text: String
  }

  public static func advice(for view: PlayerView, pointing: Pointing) -> Advice? {
    let asked = view.log.contains {
      if case .answered(view.side, _, _, _, _) = $0 { true } else { false }
    }
    let answered = view.log.contains {
      if case .answered(view.side.rival, _, _, _, _) = $0 { true } else { false }
    }
    let left = view.rivalCandidates
    switch view.phase {
    case .keeping(view.side):
      return Advice(
        title: "Keep a secret",
        text:
          "These three colors are yours, with their real names. Keep one. Your rival will try to work out both its color and its name, and you will do the same to them."
      )
    case .turn(view.side) where view.mustCall:
      return Advice(
        title: "Your last chance",
        text:
          "Your rival has called correctly. You get one call to match them, so choose the likeliest color and name you have left."
      )
    case .turn(view.side) where left.isSolved:
      return Advice(
        title: "You have it",
        text: "Only one color and one name are left. Choose them both, and then call.")
    case .turn(view.side) where !asked && pointing.color == nil:
      return Advice(
        title: "Point at a color",
        text:
          "Choose any color on the table. A middling one is best: about half the others should be lighter, and half darker."
      )
    case .turn(view.side) where !asked && pointing.name == nil:
      return Advice(
        title: "Point at a name",
        text:
          "Now choose a name. The two halves are separate questions, so the name doesn’t have to match the color."
      )
    case .turn(view.side) where !asked:
      return Advice(
        title: "Ask",
        text:
          "Your rival must tell you one true thing about each half, but they choose which. The counts show what each of their cards would leave you."
      )
    case .turn(view.side) where !answered:
      return Advice(
        title: "Ask again",
        text: "Whatever can’t be the secret is crossed out for you.")
    case .turn(view.side):
      return Advice(
        title: "Close in",
        text:
          "Look at the cards your rival has left. When a card is down, they can’t hide behind it, so ask the question that card would have dodged."
      )
    case .answering(view.side) where !answered:
      return Advice(
        title: "Answer truthfully",
        text:
          "Play one card for the color and one for the name. Every card is true. The best one leaves your rival the most to choose from."
      )
    case .answering(view.side):
      return Advice(
        title: "Mind your cards",
        text: "A card you play stays down until that hand is empty. Then the whole hand comes back."
      )
    case .over:
      return Advice(
        title: "That’s the game",
        text:
          "The paint card below shows every color with its real name. Learning a few gives you an edge that no bot has."
      )
    default:
      return nil
    }
  }
}
