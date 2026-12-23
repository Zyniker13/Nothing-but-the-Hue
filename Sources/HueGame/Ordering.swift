import HueCore

/// Ways to lay out the colors. Sorting by a measure turns a difference in
/// color into a difference in place, which anyone can read.
public enum ColorOrder: String, Codable, CaseIterable, Sendable, Identifiable {
  case table, light, bold, hue
  public var id: Self { self }

  public var title: String {
    switch self {
    case .table: "As dealt"
    case .light: "Light to dark"
    case .bold: "Bold to soft"
    case .hue: "Round the wheel"
    }
  }

  public func arrange(_ colors: [ColorFace]) -> [ColorFace] {
    switch self {
    case .table: colors
    case .light: colors.sorted { $0.point.lightness > $1.point.lightness }
    case .bold: colors.sorted { $0.point.chroma > $1.point.chroma }
    case .hue: colors.sorted { $0.point.hue < $1.point.hue }
    }
  }
}

public enum NameOrder: String, Codable, CaseIterable, Sendable, Identifiable {
  case alphabet, kind
  public var id: Self { self }

  public var title: String {
    switch self {
    case .alphabet: "A to Z"
    case .kind: "By kind"
    }
  }

  /// Names in sections. A to Z is one section with no heading.
  public func arrange(_ names: [NameFace]) -> [NameSection] {
    switch self {
    case .alphabet: [NameSection(kind: nil, names: names)]
    case .kind:
      Kind.allCases.compactMap { kind in
        let members = names.filter { $0.kind == kind }
        return members.isEmpty ? nil : NameSection(kind: kind, names: members)
      }
    }
  }
}

public struct NameSection: Hashable, Sendable, Identifiable {
  public let kind: Kind?
  public let names: [NameFace]
  public var id: String { kind?.rawValue ?? "all" }
}
