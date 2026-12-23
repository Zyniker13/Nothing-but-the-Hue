import ColorBook
import SwiftUI

struct RulesSheet: View {
  @Environment(\.dismiss) private var dismiss

  private let rules: [(String, String)] = [
    (
      "The table",
      "There are 30 colors and 30 names, and nothing says which belongs to which. Each player is dealt three colors with their names, and secretly keeps one. Find your rival’s color and its name before they find yours."
    ),
    (
      "Asking",
      "On your turn, point at one color and one name. Your rival must tell you one true thing about each. If you point at the very color or name they kept, they have to say so."
    ),
    (
      "Answering",
      "The color cards are Light, Bold, and Hue: is mine lighter or darker, bolder or softer, and which way round the color wheel? The name cards are Kind and Alphabet: is mine named after the same kind of thing, and does it come earlier or later? You choose which card to play. A played card stays down until that hand is empty, and then the whole hand comes back."
    ),
    (
      "Calling",
      "Instead of asking, you can call the color and the name. If you are wrong, your rival gets an extra question."
    ),
    (
      "Finishing",
      "Both players get the same number of turns. If the first player calls correctly, the second gets one last turn, which must end in a call. If both are right, the surer call wins: the one made with fewer pairs still possible. If those are equal too, it is a dead heat."
    ),
  ]

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          ForEach(rules, id: \.0) { title, text in
            VStack(alignment: .leading, spacing: 4) {
              Text(title).font(.headline)
              Text(text)
            }
          }
        }
        .frame(maxWidth: 600, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(20)
      }
      .foregroundStyle(Color.ink)
      .background(Color.tabletop.ignoresSafeArea())
      .navigationTitle("Rules")
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
      }
    }
    #if os(macOS)
      .frame(width: 560, height: 560)
    #endif
  }
}

struct AboutScreen: View {
  private let book = NameBook.ridgway1912

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Text("About the colors").font(.title.bold())
        Text(
          "The names come from Color Standards and Color Nomenclature, which the ornithologist Robert Ridgway published in 1912 so that naturalists could agree on what to call a color."
        )
        Text(
          "The colors were measured from a scan of the book’s printed plates. After more than a century, some have aged, and your screen shows them in its own way. The game compares the measurements, not what the screen shows, so its answers are the same on every device."
        )
        Text(
          "If colors are hard for you to tell apart, put them in order: light to dark, bold to soft, or round the wheel. VoiceOver describes every color in words."
        )
        Text(book.terms.notice).font(.footnote).foregroundStyle(Color.faintInk)
      }
      .frame(maxWidth: 600, alignment: .leading)
      .frame(maxWidth: .infinity)
      .padding(20)
    }
    .foregroundStyle(Color.ink)
    .background(Color.tabletop.ignoresSafeArea())
  }
}
