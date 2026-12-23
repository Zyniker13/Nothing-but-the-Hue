import ColorBook

/// The kind of thing a color is named after.
public typealias Kind = NameKind

/// A place on the color side of the table. Colors are laid out in shuffled
/// order, so the number says nothing about the name.
public struct ColorID: Hashable, Codable, Sendable, Comparable {
  public let raw: Int
  public init(_ raw: Int) { self.raw = raw }
  public static func < (a: ColorID, b: ColorID) -> Bool { a.raw < b.raw }
}

/// A place on the name side of the table. Names are laid out alphabetically.
public struct NameID: Hashable, Codable, Sendable, Comparable {
  public let raw: Int
  public init(_ raw: Int) { self.raw = raw }
  public static func < (a: NameID, b: NameID) -> Bool { a.raw < b.raw }
}

/// What everyone can see of a color: how it looks, but not what it is called.
public struct ColorFace: Hashable, Sendable {
  public let id: ColorID
  public let srgb: SRGB
  public let point: ColorPoint
}

/// What everyone can see of a name: the word, but not its color.
public struct NameFace: Hashable, Sendable {
  public let id: NameID
  /// The name without its color word, such as "Peacock".
  public let word: String
  public let kind: Kind
}

/// The public table: both sides of it, with nothing to say which color goes
/// with which name.
public struct Table: Hashable, Sendable {
  public let colors: [ColorFace]
  public let names: [NameFace]

  public func color(_ id: ColorID) -> ColorFace { colors[id.raw] }
  public func name(_ id: NameID) -> NameFace { names[id.raw] }
  public func contains(_ id: ColorID) -> Bool { colors.indices.contains(id.raw) }
  public func contains(_ id: NameID) -> Bool { names.indices.contains(id.raw) }
}

/// A color together with its real name.
public struct Chip: Hashable, Sendable {
  public let color: ColorID
  public let name: NameID
  /// The whole name as the book prints it, such as "Peacock Blue".
  public let fullName: String
}

/// The table plus the answers. Only the referee holds one of these.
public struct Board: Hashable, Sendable {
  public static let size = 30
  public static let handSize = 3

  public let table: Table
  /// Every chip, indexed by color.
  public let chips: [Chip]
  /// The three chips dealt to each player.
  public let deals: [[Chip]]

  public init(table: Table, chips: [Chip], deals: [[Chip]]) {
    self.table = table
    self.chips = chips
    self.deals = deals
  }
}
