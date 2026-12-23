import HueCore

/// What each of the rival's cards would leave, before the player asks. It
/// turns "is this a good question?" into numbers anyone can compare.
public struct Forecast: Hashable, Sendable, Identifiable {
  public struct Result: Hashable, Sendable {
    /// "lighter", or "the yellow way".
    public let words: String
    /// How many would still be possible after that answer.
    public let left: Int
  }

  /// The card's name, such as "Light".
  public let card: String
  /// Whether the rival still holds the card.
  public let isUp: Bool
  public let results: [Result]
  public var id: String { card }
}

extension PlayerView {
  public func forecast(for probe: ColorID) -> [Forecast] {
    let left = rivalCandidates.colors.subtracting([probe])
    let face = table.color(probe)
    func result(_ words: String, _ truth: ColorTruth) -> Forecast.Result {
      .init(words: words, left: left.count { table.fits($0, truth, against: probe) })
    }
    return ColorCard.allCases.map { card in
      let results =
        switch card {
        case .light: [result("lighter", .light(true)), result("darker", .light(false))]
        case .bold: [result("bolder", .bold(true)), result("softer", .bold(false))]
        case .hue:
          [true, false].map {
            result("the \(Wording.way(from: face, rising: $0).rawValue) way", .hue($0))
          }
        }
      return Forecast(
        card: Wording.title(card), isUp: rivalHand.colors.contains(card), results: results)
    }
  }

  public func forecast(for probe: NameID) -> [Forecast] {
    let left = rivalCandidates.names.subtracting([probe])
    let face = table.name(probe)
    func result(_ words: String, _ truth: NameTruth) -> Forecast.Result {
      .init(words: words, left: left.count { table.fits($0, truth, against: probe) })
    }
    return NameCard.allCases.map { card in
      let results =
        switch card {
        case .kind:
          [
            result("also \(Wording.phrase(face.kind))", .kind(true)),
            result("not \(Wording.phrase(face.kind))", .kind(false)),
          ]
        case .alphabet: [result("earlier", .alphabet(false)), result("later", .alphabet(true))]
        }
      return Forecast(
        card: Wording.title(card), isUp: rivalHand.names.contains(card), results: results)
    }
  }

  /// What the player would say with `card`, and how many colors an onlooker
  /// could still believe in afterward.
  public func reply(with card: ColorCard) -> (sentence: String, left: Int)? {
    guard let question, let secret, question.color != secret.color else { return nil }
    let truth = table.truth(card, of: secret.color, against: question.color)
    let left = ownExposure.colors.count { table.fits($0, truth, against: question.color) }
    return (Wording.sentence(truth, against: table.color(question.color)), left)
  }

  public func reply(with card: NameCard) -> (sentence: String, left: Int)? {
    guard let question, let secret, question.name != secret.name else { return nil }
    let truth = table.truth(card, of: secret.name, against: question.name)
    let left = ownExposure.names.count { table.fits($0, truth, against: question.name) }
    return (Wording.sentence(truth, against: table.name(question.name)), left)
  }
}
