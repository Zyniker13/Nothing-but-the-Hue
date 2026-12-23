/// The cards that answer for a color.
public enum ColorCard: String, Codable, Sendable, CaseIterable, Hashable {
  case light, bold, hue
}

/// The cards that answer for a name.
public enum NameCard: String, Codable, Sendable, CaseIterable, Hashable {
  case kind, alphabet
}

/// One true thing about a hidden color, measured against the color the asker
/// pointed at.
public enum ColorTruth: Hashable, Sendable {
  /// The asker pointed at the hidden color itself. No card is played.
  case thatOne
  /// `true`: the hidden color is lighter. `false`: it is darker.
  case light(Bool)
  /// `true`: the hidden color is bolder. `false`: it is softer.
  case bold(Bool)
  /// `true`: the hidden color lies the way that hue angles rise, such as
  /// from red toward yellow.
  case hue(Bool)
}

/// One true thing about a hidden name.
public enum NameTruth: Hashable, Sendable {
  case thatOne
  /// `true`: named after the same kind of thing.
  case kind(Bool)
  /// `true`: later in the alphabet.
  case alphabet(Bool)
}

extension Table {
  /// What `card` says about `secret` when the asker points at `probe`.
  ///
  /// The dealer never puts two colors with the same measure on one table, so
  /// "not lighter" always means "darker", and the words are always true.
  public func truth(_ card: ColorCard, of secret: ColorID, against probe: ColorID) -> ColorTruth {
    if secret == probe { return .thatOne }
    let mine = color(secret).point
    let theirs = color(probe).point
    switch card {
    case .light: return .light(mine.lightnessDifference(from: theirs) > 0)
    case .bold: return .bold(mine.chromaDifference(from: theirs) > 0)
    case .hue: return .hue(mine.hueDifference(from: theirs) > 0)
    }
  }

  public func truth(_ card: NameCard, of secret: NameID, against probe: NameID) -> NameTruth {
    if secret == probe { return .thatOne }
    switch card {
    case .kind: return .kind(name(secret).kind == name(probe).kind)
    case .alphabet: return .alphabet(secret > probe)
    }
  }

  /// Whether `candidate` could be the hidden color, given one answer.
  public func fits(_ candidate: ColorID, _ truth: ColorTruth, against probe: ColorID) -> Bool {
    switch truth {
    case .thatOne: candidate == probe
    case .light: self.truth(.light, of: candidate, against: probe) == truth
    case .bold: self.truth(.bold, of: candidate, against: probe) == truth
    case .hue: self.truth(.hue, of: candidate, against: probe) == truth
    }
  }

  public func fits(_ candidate: NameID, _ truth: NameTruth, against probe: NameID) -> Bool {
    switch truth {
    case .thatOne: candidate == probe
    case .kind: self.truth(.kind, of: candidate, against: probe) == truth
    case .alphabet: self.truth(.alphabet, of: candidate, against: probe) == truth
    }
  }
}
