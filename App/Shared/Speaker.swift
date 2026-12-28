import AVFAudio
import HueGame
import SwiftUI

/// Plays the sounds that `Synth` draws. Each is drawn once, when first needed.
@MainActor
final class Speaker {
  private var players: [Cue: AVAudioPlayer] = [:]

  init() {
    #if os(iOS)
      // Follows the silent switch and leaves the player's own music alone.
      try? AVAudioSession.sharedInstance().setCategory(.ambient)
    #endif
  }

  func play(_ cue: Cue) {
    if players[cue] == nil { players[cue] = try? AVAudioPlayer(data: Synth.wave(for: cue)) }
    guard let player = players[cue] else { return }
    player.currentTime = 0
    player.play()
  }
}

extension Cue {
  /// The same event for the hand. A device that can't be felt ignores it, and
  /// the system's own setting turns it off.
  var feeling: SensoryFeedback {
    switch self {
    case .color, .tap: .selection
    case .card: .impact(weight: .light)
    case .wrongCall: .error
    case .won: .success
    case .lost: .warning
    case .deadHeat: .impact(weight: .medium)
    }
  }
}
