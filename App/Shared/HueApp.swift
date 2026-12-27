import HueGame
import SwiftUI

@main
struct HueApp: App {
  @State private var model = AppModel()

  var body: some Scene {
    #if os(macOS)
      Window("Nothing but the Hue", id: "main") {
        RootView().environment(model).frame(minWidth: 480, minHeight: 560)
      }
      .defaultSize(width: 1180, height: 780)
    #else
      WindowGroup {
        RootView().environment(model)
      }
    #endif
  }
}

struct RootView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    NavigationStack {
      Group {
        if model.match != nil { DuelScreen() } else { HomeScreen() }
      }
      .background(Color.tabletop.ignoresSafeArea())
    }
    .tint(.ink)
    .sensoryFeedback(trigger: model.latestCue?.number) { _, _ in model.latestCue?.cue.feeling }
    .ageCheckAtLaunch()
    .task { await model.watchCloud() }
    .task {
      // Game Center may greet the player, so it waits its turn.
      await LaunchAgeCheck.shared.waitUntilFinished()
      await model.watchOnline()
    }
  }
}
