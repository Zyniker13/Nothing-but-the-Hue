import Testing

@testable import HueGame

@MainActor @Suite struct LaunchAgeCheckTests {
  @Test func theCheckFinishesAfterTheAnswerAndNotBefore() async {
    let check = LaunchAgeCheck()
    let (answers, answer) = AsyncStream<Void>.makeStream()
    check.start {
      for await _ in answers { break }
      return true
    }
    await Task.yield()
    #expect(!check.isFinished)
    check.skip()
    #expect(!check.isFinished)
    answer.yield()
    await check.waitUntilFinished()
    #expect(check.isFinished)
  }

  @Test func thePlayerIsAskedOnlyOnce() async {
    let check = LaunchAgeCheck()
    var asked = 0
    for _ in 0..<3 {
      check.start {
        asked += 1
        return true
      }
      await check.waitUntilFinished()
    }
    #expect(asked == 1)
  }

  @Test func withNoWindowTheGameGoesOnAndTheNextCallAsks() async {
    let check = LaunchAgeCheck()
    check.start { false }
    await check.waitUntilFinished()
    #expect(check.isFinished)
    await withCheckedContinuation { asked in
      check.start {
        asked.resume()
        return true
      }
    }
  }

  @Test func skippingReleasesEveryoneWhoWaits() async {
    let check = LaunchAgeCheck()
    let waiting = (0..<3).map { _ in Task { await check.waitUntilFinished() } }
    await Task.yield()
    check.skip()
    for waiter in waiting { await waiter.value }
    #expect(check.isFinished)
  }
}
