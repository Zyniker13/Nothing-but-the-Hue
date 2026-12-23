import GameKit
import Observation

/// The signed-in Game Center player, and the sign-in screen when Game Center
/// asks for one.
@MainActor
@Observable
final class GameCenter {
  static let shared = GameCenter()

  static var localPlayerID: String? {
    GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.gamePlayerID : nil
  }

  #if os(macOS)
    private var signInScreen: NSViewController?
  #else
    private var signInScreen: UIViewController?
  #endif

  /// Game Center has a sign-in screen ready to show.
  var canShowSignIn: Bool { signInScreen != nil }

  /// Asks Game Center who is playing, and calls `changed` each time the
  /// answer changes. A sign-in screen is kept until the player asks for it,
  /// so nobody who only wants a bot is interrupted.
  func signIn(changed: @escaping @MainActor () -> Void) {
    GKLocalPlayer.local.authenticateHandler = { [weak self] screen, _ in
      // GameKit calls this on the main thread.
      MainActor.assumeIsolated {
        self?.signInScreen = screen
        changed()
      }
    }
  }

  func showSignIn() {
    guard let signInScreen else { return }
    #if os(macOS)
      NSApplication.shared.keyWindow?.contentViewController?.presentAsSheet(signInScreen)
    #else
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      var top = scenes.compactMap(\.keyWindow).first?.rootViewController
      while let next = top?.presentedViewController { top = next }
      top?.present(signInScreen, animated: true)
    #endif
  }
}
