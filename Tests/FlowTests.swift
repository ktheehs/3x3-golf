import XCTest

@testable import GolfCore

final class FlowTests: XCTestCase {
  func make(_ count: Int = 4) -> Game {
    Game(names: (1...count).map(String.init), difficulties: Array(repeating: .hard, count: count))
  }

  func testAllCardsAndRecycling() {
    var game = make(9)
    XCTAssertEqual(game.stock.count, 22)
    XCTAssertEqual(game.discard.count, 1)
    XCTAssertTrue(game.players.flatMap(\.grid).allSatisfy { !$0.up })
    for _ in 0..<70 {
      let top = game.discard.last
      game.play(.stock)
      XCTAssertEqual(game.discard.last, top)
      game.play(.replace(0))
      let cards = game.players.flatMap(\.grid).map(\.card) + game.stock + game.discard
      XCTAssertEqual(Set(cards.map(\.id)), Set(0..<104))
      XCTAssertEqual(Set(cards.map(\.suit)).count, 4)
    }
  }

  func testPassAndMandatoryFinalReveals() throws {
    var game = make()
    for i in 0..<8 { game.players[0].grid[i].up = true }
    game.play(.stock)
    game.play(.reject)
    XCTAssertEqual(game.legal, [.flip(8), .pass])
    game.play(.pass)
    XCTAssertFalse(game.final)
    XCTAssertFalse(game.isAwaitingFinalDraw)
    for i in 0..<8 { game.players[1].grid[i].up = true }
    game.play(.discardPile)
    XCTAssertFalse(game.legal.contains(.reject))
    game.play(.replace(8))
    XCTAssertTrue(game.final)
    for i in [2, 3, 0] {
      XCTAssertEqual(game.current, i)
      XCTAssertTrue(game.isAwaitingFinalDraw)
      let fromDiscard = i == 2
      game.play(fromDiscard ? .discardPile : .stock)
      XCTAssertFalse(game.isAwaitingFinalDraw)
      game = try JSONDecoder().decode(Game.self, from: JSONEncoder().encode(game))
      XCTAssertFalse(game.isAwaitingFinalDraw)
      game.play(fromDiscard ? .replace(0) : .reject)
      XCTAssertTrue(game.players[i].grid.allSatisfy(\.up))
    }
    XCTAssertTrue(game.finished)
    XCTAssertFalse(game.isAwaitingFinalDraw)
    XCTAssertTrue(game.legal.isEmpty)
    game.nextHole()
    XCTAssertEqual(game.current, 1)
    XCTAssertEqual(game.hole, 2)
    XCTAssertFalse(game.final)
    XCTAssertFalse(game.isAwaitingFinalDraw)
  }

  func testArchiveAndNineHoles() throws {
    var archive = Archive()
    archive.start(make())
    for hole in 1...9 {
      for i in 0..<9 {
        for _ in 0..<4 {
          archive.play(.stock)
          archive.play(.replace(i))
        }
      }
      XCTAssertEqual(archive.game?.finished, true)
      XCTAssertEqual(archive.game?.players[0].scores.count, hole)
      archive.play(.stock)
      archive.game?.nextHole()
    }
    let copy = try JSONDecoder().decode(Archive.self, from: JSONEncoder().encode(archive))
    XCTAssertEqual(copy.records.count, 1)
    XCTAssertEqual(copy.game, archive.game)
  }

  func testMatchesAndHardSquare() {
    func score(_ ids: [Int]) -> Breakdown {
      Scoring.evaluate(ids.map { $0 < 0 ? nil : Card(id: $0) })
    }
    XCTAssertEqual(score([6, 6, -1, -1, -1, -1, 6, -1, -1]).score, 21)
    XCTAssertEqual(score([6, -1, -1, 6, -1, -1, 6, -1, -1]).score, 0)
    XCTAssertEqual(score([9, -1, -1, 10, -1, -1, 11, -1, -1]).score, 30)
    let six = score([4, 4, 4, 4, 4, 4, -1, -1, -1])
    XCTAssertEqual(six.score, -10)
    XCTAssertEqual(six.squares.count, 1)
    var game = make()
    for (i, id) in [(0, 7), (1, 20), (3, 33)] {
      game.players[0].grid[i] = Slot(card: Card(id: id), up: true)
    }
    game.discard = [Card(id: 46)]
    game.play(.discardPile)
    XCTAssertEqual(AI.choose(game.observation(), level: .hard), .replace(4))
  }
}
