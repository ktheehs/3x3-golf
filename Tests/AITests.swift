import XCTest

@testable import GolfCore

final class AITests: XCTestCase {
  func testExtraHardCompletesSquareOnLastTurn() throws {
    let grid = [7, 20, 2, 33, 9, 5, 1, 3, 4].map { Optional(Card(id: $0)) }
    let held = Card(id: 46)
    let view = AIObservation(
      grids: [grid], totals: [0], current: 0, discard: [], held: held,
      legal: (0..<9).map(Move.replace) + [.reject], final: true, hole: 9,
      seen: grid.compactMap { $0 })
    XCTAssertEqual(AI.choose(view, level: .extraHard), .replace(4))
    let encoded = try JSONEncoder().encode(Difficulty.extraHard)
    XCTAssertEqual(try JSONDecoder().decode(Difficulty.self, from: encoded), .extraHard)
  }

  func testExtraHardAvoidsGivingNextPlayerASquare() {
    // Only tens remain unseen, so all possible deals have the same ranks.
    let grids = [
      [14, 15, 16, 17, 18, 19, 20, 21, 24],
      [10, 11, 0, 1, 2, 3, 4, 5, -1],
      [23, 36, 6, 49, 7, 8, 13, 27, -1],
    ].map { ids in ids.map { $0 < 0 ? nil : Card(id: $0) } }
    let held = Card(id: 12)
    let known = (0..<104).filter { ![9, 22, 35].contains($0) }.map(Card.init(id:))
    let discard = known.filter { $0 != held && !grids.joined().contains($0) }
    let view = AIObservation(
      grids: grids, totals: [100, 0, 0], current: 1, discard: discard, held: held,
      legal: (0..<9).map(Move.replace), final: true, hole: 9, seen: known)
    // Exchanging either face card for a king saves ten. Only the jack
    // lets the final opponent complete a square.
    let choice = ExtraHard.choose(view, candidates: [(.replace(0), 0), (.replace(1), 0)])
    XCTAssertEqual(choice, .replace(1))
  }

  func testSimulationPreservesPublicStateAndFinalTurnOrder() {
    var game = Game(names: ["A", "B", "C"], difficulties: [.hard, .easy, .extraHard])
    for i in 0..<8 { game.players[0].grid[i].up = true }
    game.play(.stock)
    game.play(.replace(8))
    game.play(.stock)
    game.play(.reject)
    game.play(.discardPile)
    let view = game.observation()
    let known = Set(view.seen + [view.held!])
    let unseen = (0..<104).map(Card.init(id:)).filter { !known.contains($0) }
    var simulated = Game(simulating: view, unseen: unseen)
    XCTAssertEqual(simulated.observation(), view)
    XCTAssertFalse(simulated.legal.contains(.reject))
    simulated.play(.replace(0))
    XCTAssertTrue(simulated.finished)
    XCTAssertEqual(simulated.players.map { $0.grid.count }, [9, 9, 9])
  }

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
    let names = ["Human", "Easy", "Medium", "Hard", "Extra Hard"]
    let levels: [Difficulty] = [.medium, .easy, .medium, .hard, .extraHard]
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
    XCTAssertEqual(game.players.map { $0.scores.count }, [9, 9, 9, 9, 9])
    XCTAssertTrue(game.players.allSatisfy { $0.total >= -90 })
  }
}
