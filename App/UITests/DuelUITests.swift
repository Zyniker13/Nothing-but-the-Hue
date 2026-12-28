import XCTest

/// Plays whole duels through the screens, the way a person would.
@MainActor
final class DuelUITests: XCTestCase {
  private var app: XCUIApplication!

  override func setUp() async throws {
    continueAfterFailure = false
    app = XCUIApplication()
    app.launchEnvironment = ["HUE_UI_TEST": "1", "HUE_SEED": "1912"]
    #if os(macOS)
      // Without this, a relaunched Mac app can come up without its window.
      app.launchArguments = ["-ApplePersistenceIgnoreState", "YES"]
    #endif
  }

  func testTheLessonPlaysThroughToThePaintCard() {
    app.launch()
    keepPicture("home")
    press("lesson")
    XCTAssertTrue(app.descendants(matching: .any)["advice"].waitForExistence(timeout: 5))
    keepPicture("keep")
    press("keep0")
    playToTheEnd(pictures: true)
    keepPicture("result")
    press("again")
    XCTAssertTrue(button("keep0").waitForExistence(timeout: 5))
  }

  func testTheDailyDuelCountsOnlyOnce() {
    app.launch()
    press("daily")
    press("keep1")
    playToTheEnd(pictures: false)
    app.buttons["Home"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["Today’s duel"].waitForExistence(timeout: 5))
    XCTAssertFalse(button("daily").exists)
  }

  func testAnUnfinishedDuelIsWaitingAfterARelaunch() {
    app.launch()
    press("playBot")
    press("keep0")
    XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 5))
    app.terminate()
    app.launchEnvironment["HUE_KEEP_STATE"] = "1"
    app.launch()
    app.buttons["Go on with your duel"].tap()
    XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 5))
  }

  #if os(iOS)
    func testADuelCanBePlayedSideways() {
      XCUIDevice.shared.orientation = .landscapeLeft
      defer { XCUIDevice.shared.orientation = .portrait }
      app.launch()
      press("playBot")
      XCTAssertTrue(button("keep0").waitForExistence(timeout: 5))
      keepPicture("sideways-keep")
      press("keep0")
      XCTAssertTrue(button("ask").waitForExistence(timeout: 20))
      show("Colors")
      keepPicture("sideways-colors")
      pickOneStillPossible("color")
      show("Names")
      pickOneStillPossible("name")
      keepPicture("sideways-ready")
      XCTAssertTrue(button("ask").isHittable, "the question should be in reach without scrolling")
      press("ask")
      XCTAssertTrue(button("answer").waitForExistence(timeout: 20))
      keepPicture("sideways-answering")
    }
  #endif

  func testSoundStaysOffAfterARelaunch() {
    app.launch()
    let sound = app.descendants(matching: .any)["sound"].firstMatch
    XCTAssertTrue(sound.waitForExistence(timeout: 10))
    XCTAssertTrue(isOn(sound))
    flip(sound)
    XCTAssertFalse(isOn(sound))
    app.terminate()
    app.launchEnvironment["HUE_KEEP_STATE"] = "1"
    app.launch()
    XCTAssertTrue(sound.waitForExistence(timeout: 10))
    XCTAssertFalse(isOn(sound))
  }

  private func isOn(_ toggle: XCUIElement) -> Bool { "\(toggle.value ?? "")" == "1" }

  /// A tap in the middle of a wide row misses the switch at its end, and a tap
  /// by position doesn't scroll to its target first, as an ordinary one does.
  private func flip(_ toggle: XCUIElement) {
    #if os(macOS)
      toggle.click()
    #else
      app.swipeUp()
      keepPicture("sound")
      toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    #endif
  }

  // MARK: Playing

  private func playToTheEnd(pictures: Bool) {
    let headline = app.staticTexts["headline"]
    var turn = 0
    let deadline = Date().addingTimeInterval(240)
    while !headline.exists {
      XCTAssertLessThan(Date(), deadline, "the duel should have ended by now")
      if button("answer").exists {
        if pictures && turn == 1 { keepPicture("answering") }
        for card in ["Light", "Bold", "Hue"] where chooseIfOpen("card\(card)") { break }
        for card in ["Kind", "Alphabet"] where chooseIfOpen("card\(card)") { break }
        press("answer")
      } else if button("ask").exists {
        turn += 1
        point(turn, pictures: pictures)
      } else {
        _ = headline.waitForExistence(timeout: 0.3)
      }
    }
  }

  /// Points at something still possible on each side, and asks. After a few
  /// questions it calls instead, so that the duel always ends.
  private func point(_ turn: Int, pictures: Bool) {
    show("Colors")
    if pictures && turn == 2 { keepPicture("colors") }
    pickOneStillPossible("color")
    show("Names")
    if pictures && turn == 2 { keepPicture("names") }
    pickOneStillPossible("name")
    if pictures && turn == 2 { keepPicture("ready") }
    if turn > 6 || !button("ask").isEnabled {
      press("call")
      // The button behind the question says the same thing, but has a name.
      let confirm = app.buttons.matching(
        NSPredicate(format: "label == 'Call it' AND identifier != 'call'")
      ).firstMatch
      XCTAssertTrue(confirm.waitForExistence(timeout: 5))
      confirm.tap()
    } else {
      press("ask")
    }
  }

  private func pickOneStillPossible(_ side: String) {
    let open = app.buttons.matching(
      NSPredicate(format: "identifier BEGINSWITH %@ AND value BEGINSWITH 'Still possible'", side))
    let first = open.firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 5))
    if !first.isSelected { first.tap() }
  }

  /// A phone shows one side of the table at a time.
  private func show(_ page: String) {
    let segment = app.segmentedControls.buttons[page]
    if segment.exists { segment.tap() }
  }

  private func chooseIfOpen(_ identifier: String) -> Bool {
    let card = button(identifier)
    guard card.exists, card.isEnabled else { return false }
    card.tap()
    return true
  }

  private func button(_ identifier: String) -> XCUIElement { app.buttons[identifier].firstMatch }

  private func press(_ identifier: String) {
    let target = button(identifier)
    XCTAssertTrue(target.waitForExistence(timeout: 10), "\(identifier) never appeared")
    target.tap()
  }

  private func keepPicture(_ name: String) {
    // A button fades back after a press, and a picture taken then shows it gray.
    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
    // The app's own screenshot loses half the screen when the device is on its side.
    // On a Mac, only the window matters.
    #if os(macOS)
      let picture = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
    #else
      let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    #endif
    picture.name = name
    picture.lifetime = .keepAlways
    add(picture)
  }
}
