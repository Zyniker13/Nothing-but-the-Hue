import ColorBook
import HueCore
import HueGame
import SwiftUI

/// The table in play. Wide screens show the colors, the names, and the answers
/// side by side, and an upright tablet shows them above the question. A phone
/// shows one at a time, with the question below it, or beside it when the phone
/// lies on its side.
struct TableView: View {
  enum Page: String, CaseIterable {
    case colors = "Colors"
    case names = "Names"
    case answers = "Answers"
  }

  @Environment(AppModel.self) private var model
  @State private var page = Page.colors
  let match: Match

  private var view: PlayerView { match.view }
  private var isAnswering: Bool { view.question != nil }

  var body: some View {
    GeometryReader { space in
      if space.size.width >= 900 {
        // A small window keeps five columns of colors, so more of them show.
        // A tall screen, such as a large iPad held upright, has room for big ones.
        wide(smallestChip: space.size.width < 1150 && space.size.height < 900 ? 50 : 84)
      } else if space.size.height < 480 && space.size.width >= 560 {
        sideways
      } else if space.size.width >= 680 {
        tablet
      } else {
        narrow
      }
    }
    .onChange(of: model.pointing) { old, new in
      // On a phone, pointing at a color leads on to the names.
      if old.color == nil, new.color != nil, new.name == nil { page = .names }
    }
    .onChange(of: isMyTurn) { if isMyTurn { page = .colors } }
  }

  private var isMyTurn: Bool { view.phase == .turn(view.side) }

  private func wide(smallestChip: CGFloat) -> some View {
    HStack(alignment: .top, spacing: 24) {
      ScrollView { ColorsPane(view: view, smallestChip: smallestChip).padding(.vertical, 20) }
        .frame(maxWidth: .infinity)
      ScrollView { NamesPane(view: view).padding(.vertical, 20) }
        .frame(width: 300)
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          advice
          if isAnswering { AnswerPane(view: view) } else { AskPane(match: match) }
          AdmissionsPane(view: view)
        }
        .padding(.vertical, 20)
      }
      .frame(width: 320)
    }
    .padding(.horizontal, 24)
  }

  @ViewBuilder private var tablet: some View {
    if isAnswering {
      answering
    } else {
      VStack(spacing: 0) {
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            advice
            LatestAnswer(view: view)
            HStack(alignment: .top, spacing: 24) {
              VStack(alignment: .leading, spacing: 28) {
                ColorsPane(view: view, smallestChip: 76)
                AdmissionsPane(view: view)
              }
              .frame(maxWidth: .infinity)
              NamesPane(view: view).frame(width: 290)
            }
          }
          .padding(20)
        }
        question
      }
    }
  }

  @ViewBuilder private var narrow: some View {
    if isAnswering {
      answering
    } else {
      VStack(spacing: 0) {
        pages
        question
      }
    }
  }

  @ViewBuilder private var sideways: some View {
    if isAnswering {
      answering
    } else {
      HStack(spacing: 0) {
        pages
        ScrollView { AskPane(match: match) }
          .frame(width: 290)
          .background(Color.card)
      }
    }
  }

  private var answering: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        advice
        LatestAnswer(view: view)
        AnswerPane(view: view)
        AdmissionsPane(view: view)
      }
      .padding(16)
    }
  }

  private var question: some View {
    AskPane(match: match).shadow(color: .black.opacity(0.12), radius: 6, y: -2)
  }

  /// One side of the table at a time, with a switch between them.
  private var pages: some View {
    VStack(spacing: 0) {
      Picker("Show", selection: $page) {
        ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      .labelsHidden()
      .pickerStyle(.segmented)
      .padding(.horizontal, 16)
      .padding(.vertical, 10)
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          advice
          if page != .answers { LatestAnswer(view: view) }
          switch page {
          case .colors: ColorsPane(view: view)
          case .names: NamesPane(view: view)
          case .answers: AdmissionsPane(view: view)
          }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
      }
    }
  }

  @ViewBuilder private var advice: some View {
    if match.mode == .lesson, let advice = Lesson.advice(for: view, pointing: model.pointing) {
      AdviceCard(advice: advice)
    }
  }
}

/// What the rival last said. On a phone the answers have a page of their own,
/// so the newest one also stays in sight.
struct LatestAnswer: View {
  let view: PlayerView

  var body: some View {
    if let words = Wording.latestAnswer(to: view) {
      VStack(alignment: .leading, spacing: 2) {
        Text("Your rival’s last answer").font(.footnote).foregroundStyle(Color.faintInk)
        Text("“\(words)”").font(.callout.weight(.semibold))
      }
      .accessibilityElement(children: .combine)
    }
  }
}

/// The number of the question in which the player pointed at each item.
private struct Probes {
  var colors: [ColorID: Int] = [:]
  var names: [NameID: Int] = [:]

  init(_ view: PlayerView) {
    var number = 0
    for case .answered(view.side, let color, let name, _, _) in view.log {
      number += 1
      colors[color] = number
      names[name] = number
    }
  }
}

struct ColorsPane: View {
  @Environment(AppModel.self) private var model
  let view: PlayerView
  var smallestChip: CGFloat = 58

  var body: some View {
    @Bindable var model = model
    let left = view.rivalCandidates.colors
    let probes = Probes(view)
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("\(Wording.count(left.count, "color", "colors")) still possible").font(.headline)
        Spacer()
        Picker("Order", selection: $model.colorOrder) {
          ForEach(ColorOrder.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .accessibilityIdentifier("colorOrder")
      }
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: smallestChip, maximum: 120), spacing: 10)],
        spacing: 10
      ) {
        ForEach(model.colorOrder.arrange(view.table.colors), id: \.id) { color in
          cell(color, isLeft: left.contains(color.id), probe: probes.colors[color.id])
        }
      }
    }
  }

  private func cell(_ color: ColorFace, isLeft: Bool, probe: Int?) -> some View {
    let isPointed = model.pointing.color == color.id
    let isMine = view.dealt.contains { $0.color == color.id }
    return Button {
      model.pointing.color = isPointed ? nil : color.id
    } label: {
      Swatch(color: color.srgb)
        .aspectRatio(1.3, contentMode: .fit)
        .opacity(isLeft ? 1 : 0.3)
        .scaleEffect(isLeft ? 1 : 0.82)
        .overlay {
          if !isLeft && probe == nil {
            Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(Color.faintInk)
          }
        }
        .overlay(alignment: .topLeading) { if let probe { NumberDisc(number: probe) } }
        .overlay { if isPointed { Rectangle().strokeBorder(Color.ink, lineWidth: 4) } }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Wording.label(color))
    .accessibilityValue(state(isLeft: isLeft, isMine: isMine, probe: probe))
    .accessibilityAddTraits(isPointed ? .isSelected : [])
    .accessibilityIdentifier("color\(color.id.raw)")
  }
}

/// How VoiceOver tells what the fading, the crosses, and the discs show.
private func state(isLeft: Bool, isMine: Bool, probe: Int?) -> String {
  var parts = [isMine ? "Dealt to you, so ruled out" : isLeft ? "Still possible" : "Ruled out"]
  if let probe { parts.append("used in question \(probe)") }
  return parts.joined(separator: ", ")
}

struct NamesPane: View {
  @Environment(AppModel.self) private var model
  let view: PlayerView

  var body: some View {
    @Bindable var model = model
    let left = view.rivalCandidates.names
    let probes = Probes(view)
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("\(Wording.count(left.count, "name", "names")) still possible").font(.headline)
        Spacer()
        Picker("Order", selection: $model.nameOrder) {
          ForEach(NameOrder.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .accessibilityIdentifier("nameOrder")
      }
      ForEach(model.nameOrder.arrange(view.table.names)) { section in
        if let kind = section.kind {
          Text(Wording.heading(kind)).font(.subheadline.bold()).foregroundStyle(Color.faintInk)
        }
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 130), spacing: 8, alignment: .leading)],
          alignment: .leading, spacing: 2
        ) {
          ForEach(section.names, id: \.id) { name in
            row(name, isLeft: left.contains(name.id), probe: probes.names[name.id])
          }
        }
      }
    }
  }

  private func row(_ name: NameFace, isLeft: Bool, probe: Int?) -> some View {
    let isPointed = model.pointing.name == name.id
    let isMine = view.dealt.contains { $0.name == name.id }
    return Button {
      model.pointing.name = isPointed ? nil : name.id
    } label: {
      HStack(spacing: 6) {
        if let probe { NumberDisc(number: probe) }
        Text(name.printed)
          .font(.colorName)
          .strikethrough(!isLeft)
          .foregroundStyle(isPointed ? Color.card : isLeft ? Color.ink : Color.faintInk)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 8)
      .frame(minHeight: 44)
      .background(isPointed ? Color.ink : Color.card.opacity(isLeft ? 1 : 0.4))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(name.printed), \(Wording.phrase(name.kind))")
    .accessibilityValue(state(isLeft: isLeft, isMine: isMine, probe: probe))
    .accessibilityAddTraits(isPointed ? .isSelected : [])
    .accessibilityIdentifier("name\(name.id.raw)")
  }
}
