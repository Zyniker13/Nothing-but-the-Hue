import HueCore
import HueGame
import SwiftUI

/// How the duel ended, both secrets, and the paint card: every color on the
/// table beside its real name at last.
struct ResultView: View {
  @Environment(AppModel.self) private var model
  let match: Match

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        if match.mode == .lesson, let advice = Lesson.advice(for: match.view, pointing: .init()) {
          AdviceCard(advice: advice)
        }
        Text(headline).font(.title.bold()).accessibilityIdentifier("headline")
        if let sureness = match.duel.sureness, sureness.count == 2 {
          Text(surenessText(sureness)).foregroundStyle(Color.faintInk)
        }
        secrets
        actions
        Text("The paint card").font(.title2.bold())
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 104, maximum: 160), spacing: 12, alignment: .top)],
          spacing: 16
        ) {
          ForEach(ColorOrder.hue.arrange(match.duel.board.table.colors), id: \.id) { color in
            let chip = match.duel.board.chips[color.id.raw]
            VStack(alignment: .leading, spacing: 4) {
              Swatch(color: color.srgb).aspectRatio(1.3, contentMode: .fit)
              Text(chip.printedName).font(.system(.footnote, design: .serif).weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(chip.printedName), \(color.point.spokenDescription)")
          }
        }
      }
      .frame(maxWidth: 820)
      .frame(maxWidth: .infinity)
      .padding(20)
    }
  }

  private var headline: String {
    guard case .over(let outcome) = match.duel.phase else { return "" }
    guard let side = match.localSide else {
      return outcome.winner.map { "\($0.playerName) wins" } ?? "Dead heat"
    }
    return Wording.headline(outcome, for: side)
  }

  private func label(_ side: Side) -> String {
    guard let local = match.localSide else { return side.playerName }
    return side == local ? "You" : "Your rival"
  }

  private func surenessText(_ sureness: [Side: Int]) -> String {
    let parts = Side.allCases.map { side in
      "\(label(side)) called with \(Wording.count(sureness[side] ?? 0, "pair", "pairs")) still possible."
    }
    return parts.joined(separator: " ")
  }

  private var secrets: some View {
    HStack(alignment: .top, spacing: 16) {
      ForEach(Side.allCases, id: \.self) { side in
        if let chip = match.duel.revealed?[side] {
          let tally = match.duel.tally(for: side)
          VStack(alignment: .leading, spacing: 6) {
            Text("\(label(side)) hid").font(.callout).foregroundStyle(Color.faintInk)
            Swatch(color: match.duel.board.table.color(chip.color).srgb).frame(height: 96)
            Text(chip.printedName).font(.colorTitle)
            Text(
              "Asked \(Wording.count(tally.questions, "question", "questions"))"
                + (tally.wrongCalls > 0
                  ? ", with \(Wording.count(tally.wrongCalls, "wrong call", "wrong calls"))" : "")
            )
            .font(.callout)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(12)
          .background(Color.card)
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  @ViewBuilder private var actions: some View {
    switch match.mode {
    case .daily(let day):
      if let result = model.scorebook.daily(on: day) {
        ShareLink("Share your result", item: result.shareText).buttonStyle(OutlineButton())
      }
    case .online:
      EmptyView()
    case .bot, .passing, .lesson:
      Button(match.mode == .lesson ? "Play a full duel" : "Play again") { model.playAgain() }
        .buttonStyle(MainButton())
        .accessibilityIdentifier("again")
    }
  }
}
