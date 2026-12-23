import ColorBook
import HueCore

/// Every sentence the game builds out of a duel. Screens and VoiceOver both
/// use these, so what is seen and what is spoken always agree.
public enum Wording {
  /// What the owner of the secret says about their color.
  public static func sentence(_ truth: ColorTruth, against probe: ColorFace) -> String {
    switch truth {
    case .thatOne: "That is my color."
    case .light(true): "Mine is lighter."
    case .light(false): "Mine is darker."
    case .bold(true): "Mine is bolder."
    case .bold(false): "Mine is softer."
    case .hue(let rising):
      "Mine lies the \(way(from: probe, rising: rising).rawValue) way round the wheel."
    }
  }

  public static func sentence(_ truth: NameTruth, against probe: NameFace) -> String {
    switch truth {
    case .thatOne: "That is my name."
    case .kind(true): "Mine is also \(phrase(probe.kind))."
    case .kind(false): "Mine is not \(phrase(probe.kind))."
    case .alphabet(true): "Mine is later in the alphabet."
    case .alphabet(false): "Mine is earlier in the alphabet."
    }
  }

  /// Both halves of an answer together.
  public static func answer(
    _ colorTruth: ColorTruth, _ nameTruth: NameTruth, _ color: ColorID, _ name: NameID,
    on table: Table
  ) -> String {
    sentence(colorTruth, against: table.color(color)) + " "
      + sentence(nameTruth, against: table.name(name))
  }

  /// The answer to this player's newest question.
  public static func latestAnswer(to view: PlayerView) -> String? {
    for case .answered(view.side, let color, let name, let colorTruth, let nameTruth)
      in view.log.reversed()
    {
      return answer(colorTruth, nameTruth, color, name, on: view.table)
    }
    return nil
  }

  /// The hue a quarter turn away, which names that half of the wheel.
  public static func way(from probe: ColorFace, rising: Bool) -> HueWord {
    HueWord(hue: probe.point.hue + (rising ? 1 : -1) * ColorPoint.fullTurn / 4)
  }

  public static func phrase(_ kind: Kind) -> String {
    switch kind {
    case .plant: "a plant"
    case .animal: "an animal"
    case .mineral: "a mineral"
    case .chemist: "from the chemist"
    case .place: "a place"
    case .person: "a person or a people"
    case .food: "a food"
    case .thing: "an object"
    }
  }

  /// Where one name comes from, as a line of its own.
  public static func origin(_ kind: Kind) -> String {
    kind == .chemist ? "A name from the chemist" : "Named after \(phrase(kind))"
  }

  /// The book's names with the apostrophes that the rest of the game uses.
  static func typeset(_ name: String) -> String {
    name.replacing("'", with: "’")
  }

  public static func heading(_ kind: Kind) -> String {
    switch kind {
    case .plant: "Plants"
    case .animal: "Animals"
    case .mineral: "Minerals"
    case .chemist: "From the chemist"
    case .place: "Places"
    case .person: "People"
    case .food: "Food"
    case .thing: "Objects"
    }
  }

  public static func title(_ card: ColorCard) -> String {
    switch card {
    case .light: "Light"
    case .bold: "Bold"
    case .hue: "Hue"
    }
  }

  public static func title(_ card: NameCard) -> String {
    switch card {
    case .kind: "Kind"
    case .alphabet: "Alphabet"
    }
  }

  /// "Color 7, dark, soft blue". The number is the color's place on the
  /// table, so two people can talk about it.
  public static func label(_ color: ColorFace) -> String {
    "Color \(color.id.raw + 1), \(color.point.spokenDescription)"
  }

  public static func shortLabel(_ color: ColorFace) -> String {
    "\(color.point.everydayWord) \(color.id.raw + 1)"
  }

  public static func count(_ number: Int, _ one: String, _ many: String) -> String {
    "\(number) \(number == 1 ? one : many)"
  }

  /// The headline of a finished duel, for one of its players.
  public static func headline(_ outcome: Outcome, for side: Side) -> String {
    switch outcome {
    case .won(side): "You found it first"
    case .won: "Your rival found yours first"
    case .surerCall(side): "Both right, and yours was the surer call"
    case .surerCall: "Both right, but your rival’s was the surer call"
    case .deadHeat: "Dead heat"
    }
  }
}

extension NameFace {
  /// The word as the screens print it.
  public var printed: String { Wording.typeset(word) }
}

extension Chip {
  /// The whole name as the screens print it.
  public var printedName: String { Wording.typeset(fullName) }
}
