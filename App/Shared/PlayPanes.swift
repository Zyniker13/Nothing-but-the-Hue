import HueCore
import HueGame
import SwiftUI

/// What the player is pointing at, what the rival could say, and the two
/// things to do about it: ask or call.
struct AskPane: View {
  @Environment(AppModel.self) private var model
  @State private var confirmsCall = false
  let match: Match

  private var view: PlayerView { match.view }
  private var isMyTurn: Bool { view.phase == .turn(view.side) && !model.isSending }

  var body: some View {
    CardPanel {
      Text(status).font(.headline).accessibilityIdentifier("status")
      if isMyTurn {
        pointing
        HStack(spacing: 12) {
          Button("Ask") {
            if let (color, name) = pair { model.play(.ask(color, name)) }
          }
          .buttonStyle(MainButton())
          .disabled(pair == nil || view.mustCall)
          .accessibilityIdentifier("ask")
          Button("Call it") { confirmsCall = true }
            .buttonStyle(OutlineButton())
            .disabled(pair == nil)
            .accessibilityIdentifier("call")
        }
      }
    }
    .confirmationDialog(callQuestion, isPresented: $confirmsCall, titleVisibility: .visible) {
      Button("Call it") {
        if let (color, name) = pair { model.play(.call(color, name)) }
      }
      Button("Not yet", role: .cancel) {}
    } message: {
      Text(
        view.isFinalTurn
          ? "This is your last chance."
          : "If you’re wrong, your rival gets an extra question.")
    }
  }

  private var pair: (ColorID, NameID)? {
    guard let color = model.pointing.color, let name = model.pointing.name else { return nil }
    return (color, name)
  }

  private var status: String {
    if model.isSending { return "Sending your move" }
    guard isMyTurn else {
      return match.botToMove == nil ? "Waiting for your rival" : "Your rival is thinking"
    }
    if view.mustCall { return "Your rival called correctly. Make your last call." }
    if view.actionsLeft > 1 { return "Your turn, with an extra question" }
    return "Point at a color and a name"
  }

  private var callQuestion: String {
    guard let (color, name) = pair else { return "" }
    return
      "Call \(view.table.name(name).word) and the \(Wording.shortLabel(view.table.color(color)))?"
  }

  @ViewBuilder private var pointing: some View {
    if let id = model.pointing.color {
      let color = view.table.color(id)
      HStack(alignment: .top, spacing: 10) {
        MiniSwatch(color: color)
        ForecastList(
          title: color.point.spokenDescription.capitalizedFirst, forecasts: view.forecast(for: id))
      }
    }
    if let id = model.pointing.name {
      ForecastList(title: view.table.name(id).word, forecasts: view.forecast(for: id))
    }
  }
}

/// One line for each card, such as "Light: 9 lighter or 12 darker".
struct ForecastList: View {
  let title: String
  let forecasts: [Forecast]

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title).font(.subheadline.bold())
      ForEach(forecasts) { forecast in
        Text(line(forecast))
          .font(.footnote.monospacedDigit())
          .foregroundStyle(forecast.isUp ? Color.ink : Color.faintInk)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func line(_ forecast: Forecast) -> String {
    guard forecast.isUp else { return "\(forecast.card): card is down" }
    return "\(forecast.card): "
      + forecast.results.map { "\($0.left) \($0.words)" }.joined(separator: " or ")
  }
}

/// The question put to the player, and the cards to answer it with.
struct AnswerPane: View {
  @Environment(AppModel.self) private var model
  let view: PlayerView

  var body: some View {
    if let question = view.question, let secret = view.secret {
      let probe = view.table.color(question.color)
      CardPanel {
        Text("Your rival points at a color and a name. Tell one truth about each.")
          .font(.headline)
        HStack(spacing: 10) {
          Swatch(color: view.table.color(secret.color).srgb).frame(width: 64, height: 50)
          VStack(alignment: .leading) {
            Text("Your secret").font(.footnote).foregroundStyle(Color.faintInk)
            Text(secret.fullName).font(.colorName)
          }
        }
        .accessibilityElement(children: .combine)
        Divider()
        HStack(spacing: 10) {
          Swatch(color: probe.srgb).frame(width: 64, height: 50)
          Text("They point at this \(probe.point.everydayWord)").font(.subheadline.bold())
        }
        .accessibilityElement(children: .combine)
        if question.color == secret.color {
          hit("That is your color, so you have to say so.")
        } else {
          ForEach(ColorCard.allCases, id: \.self) { card in
            AnswerCard(
              title: Wording.title(card), reply: view.reply(with: card), noun: ("color", "colors"),
              isUp: view.hand.colors.contains(card), isChosen: model.colorCard == card
            ) { model.colorCard = card }
          }
        }
        Divider()
        Text("They point at \(view.table.name(question.name).word)").font(.subheadline.bold())
        if question.name == secret.name {
          hit("That is your name, so you have to say so.")
        } else {
          ForEach(NameCard.allCases, id: \.self) { card in
            AnswerCard(
              title: Wording.title(card), reply: view.reply(with: card), noun: ("name", "names"),
              isUp: view.hand.names.contains(card), isChosen: model.nameCard == card
            ) { model.nameCard = card }
          }
        }
        Button("Answer") { model.play(.answer(model.colorCard, model.nameCard)) }
          .buttonStyle(MainButton())
          .disabled(
            model.isSending
              || (model.colorCard == nil && question.color != secret.color)
              || (model.nameCard == nil && question.name != secret.name)
          )
          .accessibilityIdentifier("answer")
      }
    }
  }

  private func hit(_ text: String) -> some View {
    Text(text).font(.callout).padding(.vertical, 6)
  }
}

struct AnswerCard: View {
  let title: String
  let reply: (sentence: String, left: Int)?
  let noun: (String, String)
  let isUp: Bool
  let isChosen: Bool
  let choose: () -> Void

  var body: some View {
    Button(action: choose) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(isUp ? "“\(reply?.sentence ?? "")”" : title).font(.body.weight(.semibold))
          Text(
            isUp ? "Leaves \(Wording.count(reply?.left ?? 0, noun.0, noun.1))" : "This card is down"
          )
          .font(.footnote.monospacedDigit())
        }
        Spacer(minLength: 0)
        if isChosen { Image(systemName: "checkmark").accessibilityHidden(true) }
      }
      .multilineTextAlignment(.leading)
      .foregroundStyle(isChosen ? Color.card : isUp ? Color.ink : Color.faintInk)
      .padding(10)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .background(isChosen ? Color.ink : Color.clear)
      .overlay(
        Rectangle().strokeBorder(
          isUp ? Color.ink : Color.faintInk,
          style: StrokeStyle(lineWidth: 1.5, dash: isUp ? [] : [4, 3]))
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isUp)
    .accessibilityAddTraits(isChosen ? .isSelected : [])
    .accessibilityIdentifier("card\(title)")
  }
}

/// Everything both players have said so far, and the cards each has left.
struct AdmissionsPane: View {
  let view: PlayerView

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      half("What your rival has admitted", asker: view.side, empty: "Nothing yet. Ask a question.")
      hand("Cards they have left", view.rivalHand)
      half("What you have admitted", asker: view.side.rival, empty: "Nothing yet.")
      hand("Cards you have left", view.hand)
    }
  }

  private func half(_ title: String, asker: Side, empty: String) -> some View {
    let entries = Array(entries(by: asker).enumerated().reversed())
    return VStack(alignment: .leading, spacing: 10) {
      Text(title).font(.headline)
      if entries.isEmpty { Text(empty).foregroundStyle(Color.faintInk) }
      ForEach(entries, id: \.offset) { index, event in entry(index + 1, event) }
    }
  }

  private func entries(by asker: Side) -> [Event] {
    view.log.filter {
      switch $0 {
      case .answered(let side, _, _, _, _), .called(let side, _, _, _): side == asker
      }
    }
  }

  private func entry(_ number: Int, _ event: Event) -> some View {
    CardPanel {
      switch event {
      case .answered(_, let color, let name, let colorTruth, let nameTruth):
        header(color, name)
        Text(
          "“\(Wording.sentence(colorTruth, against: view.table.color(color))) \(Wording.sentence(nameTruth, against: view.table.name(name)))”"
        )
        .font(.body.weight(.semibold))
      case .called(_, let color, let name, let correct):
        header(color, name)
        Text(correct ? "A correct call" : "A wrong call").font(.body.weight(.semibold))
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func header(_ color: ColorID, _ name: NameID) -> some View {
    HStack(spacing: 8) {
      MiniSwatch(color: view.table.color(color))
      Text("and \(view.table.name(name).word)").foregroundStyle(Color.faintInk)
    }
  }

  private func hand(_ title: String, _ hand: AnswerHand) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.subheadline.bold())
      HStack(spacing: 6) {
        ForEach(ColorCard.allCases, id: \.self) {
          tag(Wording.title($0), isUp: hand.colors.contains($0))
        }
      }
      HStack(spacing: 6) {
        ForEach(NameCard.allCases, id: \.self) {
          tag(Wording.title($0), isUp: hand.names.contains($0))
        }
      }
    }
  }

  private func tag(_ title: String, isUp: Bool) -> some View {
    Text(title)
      .font(.callout.weight(.semibold))
      .foregroundStyle(isUp ? Color.ink : Color.faintInk)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(isUp ? Color.card : Color.clear)
      .overlay {
        if !isUp {
          Rectangle().strokeBorder(Color.faintInk, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
      }
      .accessibilityLabel("\(title), \(isUp ? "still in hand" : "down")")
  }
}
