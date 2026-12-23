import Foundation
import HueCore

// duel-sim [duels] [firstSkill] [secondSkill]
let arguments = CommandLine.arguments.dropFirst()
let duels = arguments.first.flatMap { Int($0) } ?? 400
let named = arguments.dropFirst().compactMap { Bot.Skill(rawValue: $0) }
let pairings: [(Bot.Skill, Bot.Skill)] =
  named.count == 2
  ? [(named[0], named[1])]
  : Bot.Skill.allCases.flatMap { a in Bot.Skill.allCases.map { (a, $0) } }

let dealer = Dealer()
for (first, second) in pairings {
  var wins = [0, 0]
  var heats = 0
  var wrongCalls = 0
  var questions: [Int] = []
  for seed in 0..<UInt64(duels) {
    var duel = Duel(board: dealer.board(seed: seed))
    let bots = [Bot(skill: first, seed: seed &* 2), Bot(skill: second, seed: seed &* 2 &+ 1)]
    while let mover = duel.mover {
      guard let move = bots[mover.rawValue].move(for: duel.view(for: mover)) else {
        fatalError("no move")
      }
      do { try duel.apply(move) } catch { fatalError("illegal move \(move): \(error)") }
    }
    var asked = [0, 0]
    for event in duel.log {
      switch event {
      case .answered(let asker, _, _, _, _): asked[asker.rawValue] += 1
      case .called(_, _, _, let correct): if !correct { wrongCalls += 1 }
      }
    }
    questions.append(asked.max()!)
    switch duel.phase {
    case .over(let outcome) where outcome.winner != nil: wins[outcome.winner!.rawValue] += 1
    default: heats += 1
    }
  }
  questions.sort()
  func percent(_ n: Int) -> String { "\(Int((Double(n) * 100 / Double(duels)).rounded()))%" }
  print(
    "\(first.rawValue) v \(second.rawValue): first \(percent(wins[0])), second \(percent(wins[1])),",
    "dead heat \(percent(heats)); questions median \(questions[duels / 2]),",
    "p90 \(questions[duels * 9 / 10]), max \(questions.last!); wrong calls per duel",
    String(format: "%.2f", Double(wrongCalls) / Double(duels)))
}
