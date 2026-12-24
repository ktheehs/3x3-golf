import XCTest

@testable import GolfCore

final class AITests: XCTestCase {
  func testDiscardDrawIsEvaluatedAsMandatoryUse() {
    let card = Card(id: 12)
    let draw = AIObservation(
      grids: [Array(repeating: nil, count: 9)], totals: [0], current: 0,
      discard: [card], held: nil, legal: [.discardPile], final: false,
      hole: 1, seen: [card])
    XCTAssertEqual(AI.choose(draw, level: .hard), .discardPile)

    let held = AIObservation(
      grids: draw.grids, totals: [0], current: 0, discard: [], held: card,
      legal: (0..<9).map(Move.replace), final: false, hole: 1, seen: [card])
    guard case .replace = AI.choose(held, level: .hard) else {
      return XCTFail("A discard draw must be placed into a grid slot")
    }
  }

  func testEveryDifficultyChoosesLegalMovesAcrossPlayerCounts() {
    for count in 4...9 {
      for level in Difficulty.allCases {
        let names = (0..<count).map { "P\($0)" }
        let difficulties = Array(repeating: level, count: count)
        var game = Game(names: names, difficulties: difficulties)
        var steps = 0
        while !game.finished && steps < 10000 {
          let observation = game.observation()
          let move = AI.choose(observation, level: level)
          XCTAssertTrue(observation.legal.contains(move), "\(level), \(count) players: \(move)")
          game.play(move)
          steps += 1
          if game.finished && game.hole < 9 { game.nextHole() }
        }
        XCTAssertTrue(game.finished, "Simulation did not finish: \(level), \(count) players")
        XCTAssertEqual(game.hole, 9)
        XCTAssertEqual(game.players.count, count)
        XCTAssertTrue(game.players.allSatisfy { $0.scores.count == 9 })
      }
    }
  }

  func testHardTournamentIncludesMixedDifficulties() {
    let names = ["Human", "Easy", "Medium", "Hard"]
    let levels: [Difficulty] = [.medium, .easy, .medium, .hard]
    var game = Game(names: names, difficulties: levels)
    var steps = 0
    while !game.finished && steps < 10000 {
      let observation = game.observation()
      let level = game.players[game.current].difficulty
      let move = AI.choose(observation, level: level)
      XCTAssertTrue(observation.legal.contains(move))
      game.play(move)
      steps += 1
      if game.finished && game.hole < 9 { game.nextHole() }
    }
    XCTAssertTrue(game.finished)
    XCTAssertEqual(game.players.map { $0.scores.count }, [9, 9, 9, 9])
    XCTAssertTrue(game.players.allSatisfy { $0.total >= -90 })
  }
}
