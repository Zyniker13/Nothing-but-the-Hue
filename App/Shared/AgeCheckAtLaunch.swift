import AgeCheck
import HueGame
import SwiftUI

#if os(macOS)
  import AppKit
  import Security
#else
  import UIKit
#endif

extension View {
  /// Runs the launch age check once this window is on screen.
  func ageCheckAtLaunch() -> some View { modifier(AgeCheckAtLaunch()) }
}

/// Asks Apple for the player's age range. Nothing in the game depends on the
/// answer: it has no accounts, servers, or age-limited content, so the rule is
/// `.none` and everything stays open.
private struct AgeCheckAtLaunch: ViewModifier {
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content.onChange(of: scenePhase, initial: true) { _, phase in
      if !Self.canAsk {
        LaunchAgeCheck.shared.skip()
      } else if phase == .active {
        LaunchAgeCheck.shared.start(Self.ask)
      }
    }
  }

  private static func ask() async -> Bool {
    guard let anchor else { return false }
    _ = await AgeCheck(rule: .none, askWhereNotRequired: .everywhere).run(from: anchor)
    return true
  }

  #if os(macOS)
    /// Apple answers only an app signed with the entitlement, which local and
    /// CI builds are not.
    private static let canAsk: Bool = {
      guard let task = SecTaskCreateFromSelf(nil) else { return false }
      let entitlement = "com.apple.developer.declared-age-range" as CFString
      return SecTaskCopyValueForEntitlement(task, entitlement, nil) as? Bool == true
    }()

    private static var anchor: NSWindow? {
      let app = NSApplication.shared
      return app.keyWindow ?? app.windows.first { $0.isVisible && $0.canBecomeKey }
    }
  #else
    /// The simulator has no App Store account to answer for.
    private static var canAsk: Bool {
      #if targetEnvironment(simulator)
        return false
      #else
        return true
      #endif
    }

    private static var anchor: UIViewController? {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
      var top = scene?.keyWindow?.rootViewController
      while let presented = top?.presentedViewController { top = presented }
      return top
    }
  #endif
}
