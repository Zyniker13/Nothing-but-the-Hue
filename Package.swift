// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "NothingButTheHue",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "HueCore", targets: ["HueCore"]),
    .library(name: "HueGame", targets: ["HueGame"]),
  ],
  dependencies: [
    .package(path: "Packages/ColorBook")
  ],
  targets: [
    // The rules, the dealer, and the bots. No UI, no clock, no global state.
    .target(name: "HueCore", dependencies: ["ColorBook"]),
    // Everything around a duel that needs no screen: wording, saved games, the
    // daily duel, the lesson, scores, and online turns.
    .target(name: "HueGame", dependencies: ["HueCore", "ColorBook"]),
    // Plays bots against each other and reports on balance.
    .executableTarget(name: "duel-sim", dependencies: ["HueCore"]),
    .testTarget(name: "HueCoreTests", dependencies: ["HueCore"]),
    .testTarget(name: "HueGameTests", dependencies: ["HueGame", "HueCore", "ColorBook"]),
  ]
)
