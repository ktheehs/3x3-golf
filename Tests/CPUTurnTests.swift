import XCTest

@testable import GolfCore

final class CPUTurnTests: XCTestCase {
  private func makeGame() -> Game {
    Game(
      names: ["You", "Hard", "Extra Hard", "Easy"],
      difficulties: [.medium, .hard, .extraHard, .easy])
  }

  @MainActor func testMixedOpponentsReturnControlAndFinishHole() async {
    var game = makeGame()
    for index in 0..<9 {
      XCTAssertEqual(game.current, 0)
      game.play(.stock)
      game.play(.replace(index))
      var seats: [Int] = []
      await CPUTurns.run(
        speed: 0, currentGame: { seats.count < 10 ? game : nil },
        apply: { move in
          seats.append(game.current)
          let before = game
          game.play(move)
          XCTAssertNotEqual(game, before)
        })
      // Each opponent draws, then places or rejects, possibly followed by a flip.
      XCTAssertEqual(seats, seats.sorted())
      for seat in 1...3 {
        XCTAssertTrue((2...3).contains(seats.filter { $0 == seat }.count))
      }
      if game.finished { break }
    }
    XCTAssertTrue(game.finished)
    XCTAssertEqual(game.players.map { $0.scores.count }, [1, 1, 1, 1])
  }

  @MainActor func testCancelledDecisionCannotPlayAfterResume() async throws {
    var game = makeGame()
    game.current = 2
    game.play(.stock)
    let saved = try JSONEncoder().encode(game)
    let task = Task {
      await CPUTurns.run(
        speed: 0, currentGame: { game },
        apply: { _ in XCTFail("Cancelled move was applied") },
        choose: { _, _ in
          withUnsafeCurrentTask { $0?.cancel() }
          return .reject
        })
    }
    await task.value
    XCTAssertTrue(task.isCancelled)
    game = try JSONDecoder().decode(Game.self, from: saved)
    var moves: [Move] = []
    await CPUTurns.run(
      speed: 0, currentGame: { game.current == 2 && moves.count < 3 ? game : nil },
      apply: { move in
        moves.append(move)
        game.play(move)
      },
      choose: { view, level in
        XCTAssertEqual(level, .extraHard)
        return view.held == nil ? .flip(4) : .reject
      })
    XCTAssertEqual(moves, [.reject, .flip(4)])
    XCTAssertEqual(game.current, 3)
  }

  @MainActor func testPauseWhileThinkingThenResumePendingFlip() async {
    var game = makeGame()
    game.current = 3
    game.play(.stock)
    game.play(.reject)
    var paused = false
    await CPUTurns.run(
      speed: 0, currentGame: { paused ? nil : game },
      apply: { _ in XCTFail("Played while paused") },
      choose: { _, _ in
        paused = true
        return .flip(0)
      })
    XCTAssertEqual(game.current, 3)
    paused = false
    await CPUTurns.run(speed: 0, currentGame: { paused ? nil : game }, apply: { game.play($0) })
    XCTAssertTrue(game.players[3].grid[0].up)
    XCTAssertEqual(game.current, 0)
  }

  @MainActor func testStaleDrawIsDiscardedButHistorySyncDoesNotRestartTurn() async {
    var archive = Archive()
    archive.start(makeGame())
    archive.game?.current = 1
    var decisions = 0
    var applied: [Move] = []
    await CPUTurns.run(
      speed: 0, currentGame: { applied.isEmpty && decisions < 3 ? archive.game : nil },
      apply: { move in
        applied.append(move)
        archive.play(move)
      },
      choose: { _, _ in
        decisions += 1
        if decisions == 1 {
          // Same seat and legal draws, different board.
          archive.game?.stock.swapAt(0, 1)
          return .stock
        }
        archive.mergeHistory(CloudChanges(deleted: [UUID()]))
        return .discardPile
      })
    XCTAssertEqual(decisions, 2)
    XCTAssertEqual(applied, [.discardPile])
  }
}
