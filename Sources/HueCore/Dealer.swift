import ColorBook

/// Lays a table and deals the chips. The same book and seed always give the
/// same table on every device, which is what makes the daily duel and Game
/// Center matches work.
public struct Dealer: Sendable {
  /// No two colors on a table are closer than this.
  public static let minimumDistance = 350

  private let entries: [NamedColor]

  public init(book: NameBook = .ridgway1912) {
    // A near-gray has no hue worth asking about.
    entries = book.picturable.filter { !$0.point.isNearGray }
  }

  public func board(seed: UInt64) -> Board {
    var random = SeededRNG(seed: seed)
    let picked = pick(using: &random)
    precondition(picked.count == Board.size, "the book is too small to lay a table")

    let byName = picked.sorted { ($0.root.lowercased(), $0.id) < ($1.root.lowercased(), $1.id) }
    let names = byName.enumerated().map {
      NameFace(id: NameID($0.offset), word: $0.element.root, kind: $0.element.kind!)
    }
    let colors = picked.enumerated().map {
      ColorFace(id: ColorID($0.offset), srgb: $0.element.srgb, point: $0.element.point)
    }
    let place = Dictionary(uniqueKeysWithValues: byName.enumerated().map { ($1.id, NameID($0)) })
    let chips = picked.enumerated().map {
      Chip(color: ColorID($0.offset), name: place[$0.element.id]!, fullName: $0.element.name)
    }

    let order = random.shuffled(Array(chips.indices))
    let deals = (0..<2).map { player in
      (0..<Board.handSize).map { chips[order[player * Board.handSize + $0]] }
    }
    return Board(table: Table(colors: colors, names: names), chips: chips, deals: deals)
  }

  /// Takes colors in shuffled order, skipping any that sits too close to one
  /// already taken, or that ties with it on a measure the cards compare.
  private func pick(using random: inout SeededRNG) -> [NamedColor] {
    var picked: [NamedColor] = []
    for entry in random.shuffled(entries) where picked.count < Board.size {
      let clashes = picked.contains { other in
        let turn = other.point.hueDifference(from: entry.point)
        return other.root.lowercased() == entry.root.lowercased()
          || other.point.lightness == entry.point.lightness
          || other.point.chroma == entry.point.chroma
          || turn == 0 || turn == ColorPoint.fullTurn / 2
          || other.point.distance(to: entry.point) < Self.minimumDistance
      }
      if !clashes { picked.append(entry) }
    }
    return picked
  }
}
