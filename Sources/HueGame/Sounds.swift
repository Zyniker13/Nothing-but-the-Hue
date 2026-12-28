import Foundation
import HueCore

/// Something in a duel that can be heard.
public enum Cue: Hashable, Sendable {
  /// A color was pointed at. Lighter colors sound higher, so the ear can
  /// compare two colors as well as the eye.
  case color(step: Int)
  /// A name was pointed at, or a card was picked.
  case tap
  /// A question was put, or an answer given.
  case card
  case wrongCall
  case won
  case lost
  case deadHeat

  /// The steps that lightness is heard in, from the darkest to the lightest.
  public static let steps = 0...12

  public static func color(_ color: ColorFace) -> Cue {
    // The book's colors run from about 2,000 to 9,600 in lightness.
    let step = (color.point.lightness - 2_000) * steps.count / 7_600
    return .color(step: min(max(step, steps.lowerBound), steps.upperBound))
  }

  /// What one player hears when a duel moves on, or nil when nothing changed.
  public static func after(_ old: Match, _ new: Match) -> Cue? {
    if case .over(let outcome) = new.duel.phase {
      guard old.duel.phase != new.duel.phase else { return nil }
      guard let winner = outcome.winner else { return .deadHeat }
      return new.localSide == nil || new.localSide == winner ? .won : .lost
    }
    if new.duel.log.count > old.duel.log.count,
      case .called(_, _, _, correct: false)? = new.duel.log.last
    {
      return .wrongCall
    }
    return old.duel.phase == new.duel.phase ? nil : .card
  }
}

/// Draws every sound in code, so the app carries no recordings. The same cue
/// always gives the same samples.
public enum Synth {
  public static let sampleRate = 44_100

  public static func samples(for cue: Cue) -> [Double] {
    switch cue {
    case .color(let step): return note(57 + scale[step], lasting: 0.45)
    case .tap: return note(81, lasting: 0.06, loudness: 0.12)
    case .card: return paper(lasting: 0.12)
    case .wrongCall: return tune([52, 51], every: 0.14)
    case .won: return tune([64, 69, 73, 76], every: 0.11)
    case .lost: return tune([64, 60, 57], every: 0.16)
    case .deadHeat: return tune([64, 64], every: 0.16)
    }
  }

  /// A finished sound file, ready to play.
  public static func wave(for cue: Cue) -> Data {
    let samples = samples(for: cue)
    let bytes = samples.count * 2
    var data = Data()
    func number<Number: FixedWidthInteger>(_ value: Number) {
      withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }
    data.append(contentsOf: "RIFF".utf8)
    number(UInt32(36 + bytes))
    data.append(contentsOf: "WAVEfmt ".utf8)
    number(UInt32(16))
    number(UInt16(1))  // Plain samples.
    number(UInt16(1))  // One channel.
    number(UInt32(sampleRate))
    number(UInt32(sampleRate * 2))
    number(UInt16(2))
    number(UInt16(16))
    data.append(contentsOf: "data".utf8)
    number(UInt32(bytes))
    for sample in samples { number(Int16((min(max(sample, -1), 1) * 32_767).rounded())) }
    return data
  }

  /// Two octaves of a five-note scale and one more, so any two colors sound
  /// well after each other. Counted in half steps.
  static let scale = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28]

  /// A soft wooden bar being struck. 69 is the A at 440 cycles a second.
  private static func note(_ pitch: Int, lasting length: Double, loudness: Double = 0.3)
    -> [Double]
  {
    let cycles = 440 * pow(2, Double(pitch - 69) / 12)
    return (0..<Int(length * Double(sampleRate))).map { index in
      let time = Double(index) / Double(sampleRate)
      let body = sin(2 * .pi * cycles * time) * exp(-7 * time)
      let strike = 0.25 * sin(2 * .pi * cycles * 3.93 * time) * exp(-30 * time)
      return loudness * edge(time, length) * (body + strike)
    }
  }

  private static func tune(_ pitches: [Int], every gap: Double) -> [Double] {
    let length = 0.5
    let step = Int(gap * Double(sampleRate))
    var mix = [Double](
      repeating: 0, count: step * (pitches.count - 1) + Int(length * Double(sampleRate)))
    for (place, pitch) in pitches.enumerated() {
      for (index, sample) in note(pitch, lasting: length, loudness: 0.22).enumerated() {
        mix[place * step + index] += sample
      }
    }
    return mix
  }

  /// A card sliding on a table: soft noise that fades.
  private static func paper(lasting length: Double) -> [Double] {
    var state: UInt32 = 1912
    var smooth = 0.0
    return (0..<Int(length * Double(sampleRate))).map { index in
      let time = Double(index) / Double(sampleRate)
      state = state &* 1_664_525 &+ 1_013_904_223
      let noise = Double(state >> 8) / Double(1 << 23) - 1
      smooth += (noise - smooth) * 0.3
      return 0.5 * edge(time, length) * smooth * exp(-22 * time)
    }
  }

  /// Fades the first and last few milliseconds, so no sound clicks.
  private static func edge(_ time: Double, _ length: Double) -> Double {
    min(1, time / 0.004, max(0, (length - time) / 0.01))
  }
}
