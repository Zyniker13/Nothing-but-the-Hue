import HueCore
import HueGame
import SwiftUI

/// Picks the right screen for the moment: keeping a secret, passing the
/// device, playing, or looking back.
struct DuelScreen: View {
  @Environment(AppModel.self) private var model
  @State private var showsRules = false

  var body: some View {
    @Bindable var model = model
    Group {
      if let match = model.match {
        if model.isPassing {
          PassingView(side: match.viewer)
        } else if match.isOver {
          ResultView(match: match)
        } else if case .keeping(let side) = match.duel.phase, side == match.viewer {
          KeepView(view: match.view, isLesson: match.mode == .lesson)
        } else {
          TableView(match: match)
        }
      }
    }
    .foregroundStyle(Color.ink)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.tabletop.ignoresSafeArea())
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("Home") { model.leave() }
      }
      ToolbarItem(placement: .primaryAction) {
        Button("Rules") { showsRules = true }
      }
    }
    .sheet(isPresented: $showsRules) { RulesSheet() }
    .alert(
      "Hold on",
      isPresented: Binding(get: { model.problem != nil }, set: { if !$0 { model.problem = nil } })
    ) {
      Button("OK") { model.problem = nil }
    } message: {
      Text(model.problem ?? "")
    }
  }
}

struct PassingView: View {
  @Environment(AppModel.self) private var model
  let side: Side

  var body: some View {
    VStack(spacing: 18) {
      Text("Pass the device to \(side.playerName)").font(.title2.bold())
      Text("\(side.playerName)’s secret shows on the next screen.")
        .foregroundStyle(Color.faintInk)
      Button("I’m \(side.playerName)") { model.takeDevice() }
        .buttonStyle(MainButton())
        .frame(maxWidth: 320)
        .accessibilityIdentifier("takeDevice")
    }
    .multilineTextAlignment(.center)
    .padding(24)
  }
}

extension Side {
  var playerName: String { self == .first ? "Player 1" : "Player 2" }
}

struct KeepView: View {
  @Environment(AppModel.self) private var model
  let view: PlayerView
  let isLesson: Bool

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        if isLesson, let advice = Lesson.advice(for: view, pointing: .init()) {
          AdviceCard(advice: advice)
        } else {
          Text("Keep one of these three").font(.title2.bold())
          Text("Your rival will try to find its color and its name.")
            .foregroundStyle(Color.faintInk)
        }
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .top, spacing: 16) {
            choices.frame(minWidth: 190, idealWidth: 210, maxWidth: .infinity)
          }
          .fixedSize(horizontal: false, vertical: true)
          VStack(spacing: 16) { choices }
        }
      }
      .frame(maxWidth: 700)
      .frame(maxWidth: .infinity)
      .padding(20)
    }
  }

  private var choices: some View {
    ForEach(Array(view.dealt.enumerated()), id: \.offset) { index, chip in
      let color = view.table.color(chip.color)
      let name = view.table.name(chip.name)
      Button {
        model.play(.keep(index))
      } label: {
        VStack(alignment: .leading, spacing: 8) {
          Swatch(color: color.srgb).frame(height: 120)
          Text(chip.printedName).font(.colorTitle)
          Text(color.point.spokenDescription.capitalizedFirst)
            .font(.callout)
          Text(Wording.origin(name.kind))
            .font(.callout)
            .foregroundStyle(Color.faintInk)
        }
        .multilineTextAlignment(.leading)
        // Cards that stand side by side are all as tall as the tallest.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .background(Color.card)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isButton)
      .accessibilityHint("Keeps this color as your secret")
      .accessibilityIdentifier("keep\(index)")
    }
  }
}

extension String {
  var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

struct AdviceCard: View {
  let advice: Lesson.Advice

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(advice.title).font(.headline)
      Text(advice.text).font(.callout)
    }
    .foregroundStyle(Color.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(14)
    .background(Color.ink)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("advice")
  }
}
