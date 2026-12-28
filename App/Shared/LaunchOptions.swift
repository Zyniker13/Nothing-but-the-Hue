import Foundation

/// Settings the UI tests pass in, through the environment because a Mac app
/// reads its launch arguments as preferences. A player's launch has none.
struct LaunchOptions {
  var seed: UInt64?
  var botPause: Duration = .milliseconds(900)
  var usesGameCenter = true
  var usesCloud = true
  var isSilent = false
  var defaults = UserDefaults.standard

  static var current: LaunchOptions {
    var options = LaunchOptions()
    let environment = ProcessInfo.processInfo.environment
    guard environment["HUE_UI_TEST"] != nil else { return options }
    options.botPause = .milliseconds(50)
    options.usesGameCenter = false
    options.usesCloud = false
    options.isSilent = true
    options.seed = environment["HUE_SEED"].flatMap(UInt64.init)
    let suite = "uiTest"
    if let defaults = UserDefaults(suiteName: suite) {
      if environment["HUE_KEEP_STATE"] == nil { defaults.removePersistentDomain(forName: suite) }
      options.defaults = defaults
    }
    return options
  }
}
