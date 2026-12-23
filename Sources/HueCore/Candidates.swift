/// The colors and names a hidden chip could still be.
public struct Candidates: Hashable, Sendable {
  public private(set) var colors: Set<ColorID>
  public private(set) var names: Set<NameID>
  private var wrongCalls: Set<PlayerView.Question> = []

  public init(colors: Set<ColorID>, names: Set<NameID>) {
    self.colors = colors
    self.names = names
  }

  public init(table: Table) {
    self.init(colors: Set(table.colors.map(\.id)), names: Set(table.names.map(\.id)))
  }

  public var isSolved: Bool { colors.count == 1 && names.count == 1 }

  /// How many color-and-name pairs are left.
  public var pairs: Int {
    colors.count * names.count
      - wrongCalls.count { colors.contains($0.color) && names.contains($0.name) }
  }

  public func allows(_ color: ColorID, _ name: NameID) -> Bool {
    colors.contains(color) && names.contains(name)
      && !wrongCalls.contains(.init(color: color, name: name))
  }

  public mutating func keep(_ truth: ColorTruth, against probe: ColorID, on table: Table) {
    colors = colors.filter { table.fits($0, truth, against: probe) }
    settle()
  }

  public mutating func keep(_ truth: NameTruth, against probe: NameID, on table: Table) {
    names = names.filter { table.fits($0, truth, against: probe) }
    settle()
  }

  public mutating func rule(out color: ColorID, _ name: NameID) {
    wrongCalls.insert(.init(color: color, name: name))
    settle()
  }

  /// Drops any color or name whose every partner has been called wrongly.
  private mutating func settle() {
    guard !wrongCalls.isEmpty else { return }
    var changed = true
    while changed {
      let before = (colors.count, names.count)
      colors = colors.filter { color in names.contains { allows(color, $0) } }
      names = names.filter { name in colors.contains { allows($0, name) } }
      changed = before != (colors.count, names.count)
    }
  }
}

extension PlayerView {
  /// What this player can still believe about the rival's secret. The three
  /// chips in this player's own deal can't be it.
  public var rivalCandidates: Candidates {
    var found = narrowed(by: side)
    found = Candidates(
      colors: found.colors.subtracting(dealt.map(\.color)),
      names: found.names.subtracting(dealt.map(\.name)))
    for case .called(side, let color, let name, false) in log { found.rule(out: color, name) }
    return found
  }

  /// What an onlooker could believe about this player's own secret. The rival
  /// may know a little more, because the rival also sees their own deal.
  public var ownExposure: Candidates {
    var found = narrowed(by: side.rival)
    for case .called(side.rival, let color, let name, false) in log { found.rule(out: color, name) }
    return found
  }

  private func narrowed(by asker: Side) -> Candidates {
    var found = Candidates(table: table)
    for case .answered(asker, let color, let name, let colorTruth, let nameTruth) in log {
      found.keep(colorTruth, against: color, on: table)
      found.keep(nameTruth, against: name, on: table)
    }
    return found
  }
}
