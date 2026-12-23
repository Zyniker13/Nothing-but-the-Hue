import Foundation

/// Settings the UI tests pass in. A player's launch has none of them.
struct LaunchOptions {
  var seed: UInt64?
  var botPause: Duration = .milliseconds(900)
  var usesGameCenter = true
  var defaults = UserDefaults.standard

  static var current: LaunchOptions {
    var options = LaunchOptions()
    let arguments = ProcessInfo.processInfo.arguments
    guard arguments.contains("-uiTest") else { return options }
    options.botPause = .milliseconds(50)
    options.usesGameCenter = false
    if let index = arguments.firstIndex(of: "-seed"), index + 1 < arguments.count {
      options.seed = UInt64(arguments[index + 1])
    }
    let suite = "uiTest"
    if let defaults = UserDefaults(suiteName: suite) {
      if !arguments.contains("-keepState") { defaults.removePersistentDomain(forName: suite) }
      options.defaults = defaults
    }
    return options
  }
}
