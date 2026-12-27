import HueCore
import HueGame
import SwiftUI

struct HomeScreen: View {
  @Environment(AppModel.self) private var model
  @State private var skill = Bot.Skill.journeyman
  @State private var showsRules = false

  var body: some View {
    @Bindable var model = model
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        VStack(alignment: .leading, spacing: 6) {
          Text("Nothing but the Hue")
            .font(.system(.largeTitle, design: .serif).weight(.bold))
          Text("You must tell the truth, but you choose which truth.")
            .font(.title3)
            .foregroundStyle(Color.faintInk)
        }
        .accessibilityElement(children: .combine)
        .padding(.top, 24)

        if let saved = model.savedMatch {
          Button("Go on with your duel") { model.resume() }
            .buttonStyle(MainButton())
            .accessibilityHint(title(of: saved.mode))
        }
        if !model.scorebook.finishedLesson { lesson }
        daily
        bots
        CardPanel {
          Text("With someone else").font(.headline)
          Button("Share this device") { model.start(.passing) }
            .buttonStyle(PlainRowButton())
          NavigationLink("Play through Game Center") { OnlineScreen() }
            .buttonStyle(PlainRowButton())
        }
        CardPanel {
          Toggle("Sound", isOn: $model.playsSounds)
            .font(.body.weight(.semibold))
            .toggleStyle(.switch)
            .tint(.faintInk)
            .accessibilityIdentifier("sound")
        }
        HStack(spacing: 24) {
          Button("Rules") { showsRules = true }
          if model.scorebook.finishedLesson {
            Button("Play the lesson again") { model.start(.lesson) }
          }
          NavigationLink("About the colors") { AboutScreen() }
        }
        .buttonStyle(.plain)
        .font(.callout.weight(.semibold))
        .foregroundStyle(Color.ink)
      }
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
      .padding(20)
    }
    .foregroundStyle(Color.ink)
    .background(Color.tabletop.ignoresSafeArea())
    .sheet(isPresented: $showsRules) { RulesSheet() }
  }

  private var lesson: some View {
    CardPanel {
      Text("New here?").font(.headline)
      Text("Play a guided duel against the gentlest rival. It takes about five minutes.")
      Button("Play the lesson") { model.start(.lesson) }
        .buttonStyle(MainButton())
        .accessibilityIdentifier("lesson")
    }
  }

  private var daily: some View {
    CardPanel {
      Text("Today’s duel").font(.headline)
      if let result = model.scorebook.daily(on: model.today) {
        Text(result.shareText)
        ShareLink("Share", item: result.shareText)
      } else {
        Text("One table and one hidden color, the same for everyone today.")
        Button("Play today’s duel") { model.start(.daily(model.today)) }
          .buttonStyle(MainButton())
          .accessibilityIdentifier("daily")
      }
      let streak = model.scorebook.streak(today: model.today)
      if streak > 1 {
        Text("\(streak) days in a row").font(.callout).foregroundStyle(Color.faintInk)
      }
    }
  }

  private var bots: some View {
    CardPanel {
      Text("Against a bot").font(.headline)
      Picker("Rival", selection: $skill) {
        ForEach(Bot.Skill.allCases, id: \.self) { Text($0.title).tag($0) }
      }
      .labelsHidden()
      .pickerStyle(.segmented)
      Text(skill.summary).foregroundStyle(Color.faintInk)
      let line = model.scorebook.line(for: skill)
      if line.played > 0 {
        Text("Won \(line.won), lost \(line.lost), dead heats \(line.deadHeats)")
          .font(.callout.monospacedDigit())
      }
      Button("Play") { model.start(.bot(skill, human: .first)) }
        .buttonStyle(MainButton())
        .accessibilityIdentifier("playBot")
    }
  }

  private func title(of mode: Mode) -> String {
    switch mode {
    case .bot(let skill, _): "Against the \(skill.title.lowercased())"
    case .daily(let day): "The daily duel for \(day.code)"
    case .passing: "Two players on this device"
    case .lesson: "The lesson"
    case .online: "Game Center"
    }
  }
}

extension Bot.Skill {
  var title: String {
    switch self {
    case .apprentice: "Apprentice"
    case .journeyman: "Journeyman"
    case .master: "Master"
    }
  }

  var summary: String {
    switch self {
    case .apprentice: "Asks at random and calls too soon."
    case .journeyman: "Asks good questions, but gives a lot away."
    case .master: "Asks well, gives away little, and watches your cards."
    }
  }
}

struct MainButton: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.body.weight(.semibold))
      .foregroundStyle(Color.card)
      .padding(.horizontal, 18)
      .frame(maxWidth: .infinity, minHeight: 46)
      .background(Color.ink.opacity(configuration.isPressed ? 0.7 : 1))
      .opacity(isEnabled ? 1 : 0.35)
      .contentShape(Rectangle())
  }
}

struct OutlineButton: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.body.weight(.semibold))
      .foregroundStyle(Color.ink)
      .padding(.horizontal, 18)
      .frame(maxWidth: .infinity, minHeight: 46)
      .background(Rectangle().strokeBorder(Color.ink, lineWidth: 1.5))
      .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.35)
      .contentShape(Rectangle())
  }
}

struct PlainRowButton: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack {
      configuration.label
      Spacer()
      Image(systemName: "chevron.forward").accessibilityHidden(true)
    }
    .font(.body.weight(.semibold))
    .frame(minHeight: 44)
    .opacity(configuration.isPressed ? 0.6 : 1)
    .contentShape(Rectangle())
  }
}
