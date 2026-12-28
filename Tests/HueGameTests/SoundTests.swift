import ColorBook
import Foundation
import Testing

@testable import HueCore
@testable import HueGame

@Suite struct SoundTests {
  private let cues: [Cue] =
    Cue.steps.map { .color(step: $0) } + [.tap, .card, .wrongCall, .won, .lost, .deadHeat]

  @Test func everySoundIsClearAndNeverClips() {
    for cue in cues {
      let samples = Synth.samples(for: cue)
      let peak = samples.map(abs).max() ?? 0
      #expect(peak > 0.02 && peak < 0.95, "\(cue) peaks at \(peak)")
      #expect(abs(samples[0]) < 0.01 && abs(samples.last!) < 0.01, "\(cue) would click")
      #expect(samples == Synth.samples(for: cue))
    }
  }

  @Test func aSoundFileSaysHowLongItIs() {
    let data = Synth.wave(for: .tap)
    #expect(data.starts(with: "RIFF".utf8))
    #expect(data.count == 44 + Synth.samples(for: .tap).count * 2)
  }

  @Test func lighterColorsNeverSoundLower() {
    let colors = Dealer.standard.board(seed: 1912).table.colors
      .sorted { $0.point.lightness < $1.point.lightness }
    let steps = colors.map { color -> Int in
      guard case .color(let step) = Cue.color(color) else { return -1 }
      return step
    }
    #expect(steps == steps.sorted())
    #expect(steps.allSatisfy(Cue.steps.contains))
    #expect(Set(steps).count >= 8, "the scale is too coarse to hear a difference")
    #expect(zip(Synth.scale, Synth.scale.dropFirst()).allSatisfy { $0 < $1 })
    #expect(Synth.scale.count == Cue.steps.count)
  }

  @Test func eachMoveIsHeardAsWhatItWas() throws {
    var match = Match(mode: .bot(.apprentice, human: .first), seed: 5)
    #expect(Cue.after(match, match) == nil)
    let stand = Bot(skill: .journeyman, seed: 7)
    while let mover = match.duel.mover {
      let before = match
      let move = match.botMove() ?? stand.move(for: match.duel.view(for: mover))
      try match.play(#require(move))
      let cue = Cue.after(before, match)
      if case .over(let outcome) = match.duel.phase {
        let expected: Cue =
          outcome.winner.map { $0 == .first ? .won : .lost } ?? .deadHeat
        #expect(cue == expected)
        #expect(Cue.after(match, match) == nil)
      } else if case .called(_, _, _, correct: false)? = match.duel.log.last,
        match.duel.log.count > before.duel.log.count
      {
        #expect(cue == .wrongCall)
      } else {
        #expect(cue == .card)
      }
    }
  }
}
