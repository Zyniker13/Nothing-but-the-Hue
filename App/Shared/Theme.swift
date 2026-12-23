import ColorBook
import HueCore
import SwiftUI

extension Color {
  /// Neutral grays, so the surroundings never tint the colors in play.
  static let tabletop = Color("Tabletop")
  static let card = Color("Card")
  static let ink = Color("Ink")
  static let faintInk = Color("FaintInk")

  init(_ color: SRGB) {
    self.init(
      .sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255,
      blue: Double(color.blue) / 255)
  }
}

extension Font {
  /// Color names are set the way the old color books set them.
  static let colorName = Font.system(.body, design: .serif).weight(.bold)
  static let colorTitle = Font.system(.title2, design: .serif).weight(.bold)
}

/// A paint chip: the color in a white frame.
struct Swatch: View {
  let color: SRGB

  var body: some View {
    Rectangle()
      .fill(Color(color))
      .padding(4)
      .background(Color.white)
      .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
  }
}

/// A small chip set in a line of text.
struct MiniSwatch: View {
  let color: ColorFace

  var body: some View {
    Swatch(color: color.srgb)
      .frame(width: 34, height: 26)
      .accessibilityLabel(color.point.spokenDescription)
  }
}

/// A numbered disc that ties a question to the color and the name it used.
struct NumberDisc: View {
  let number: Int

  var body: some View {
    Text("\(number)")
      .font(.caption2.bold().monospacedDigit())
      .foregroundStyle(Color.card)
      .frame(minWidth: 20, minHeight: 20)
      .background(Circle().fill(Color.ink))
      .accessibilityHidden(true)
  }
}

struct CardPanel<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 10) { content }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(14)
      .background(Color.card)
  }
}
