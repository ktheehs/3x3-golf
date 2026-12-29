import XCTest

@testable import GolfCore

final class EngineTests: XCTestCase {
  func testCardRanksAndPoints() {
    XCTAssertEqual(Card(id: 0).rank, 1)
    XCTAssertEqual(Card(id: 12).points, 0)
    XCTAssertEqual(Card(id: 10).points, 10)
    XCTAssertEqual(Card(id: 25).rank, 13)
  }
  func testScoringVerticalPairAndSquare() {
    let pair = [
      Card(id: 0), Card(id: 13), Card(id: 4), Card(id: 26), Card(id: 6), Card(id: 7), Card(id: 8),
      Card(id: 9), Card(id: 10),
    ]
    let result = Scoring.evaluate(pair.map(Optional.some))
    XCTAssertTrue(result.pairs.contains([0, 3]))
    XCTAssertEqual(result.score, 50)
    let square = [
      Card(id: 0), Card(id: 13), Card(id: 2), Card(id: 26), Card(id: 39), Card(id: 26), Card(id: 6),
      Card(id: 7), Card(id: 8),
    ]
    XCTAssertTrue(Scoring.evaluate(square.map(Optional.some)).squares.contains([0, 1, 3, 4]))
  }
  func testThreeOfAKindInEachOfTwoColumnsLeavesTwoScoringCards() {
    let cards = [
      Card(id: 2), Card(id: 16), Card(id: 6),
      Card(id: 41), Card(id: 3), Card(id: 49),
      Card(id: 15), Card(id: 42), Card(id: 12),
    ]
    let result = Scoring.evaluate(cards.map(Optional.some))
    XCTAssertEqual(result.pairs, [[0, 3], [1, 4]])
    XCTAssertEqual(result.score, 3 + 4 + 7 + 10)
  }

  func testLowerPairAndSeparatedMatches() {
    let cards: [Card?] = [
      nil, Card(id: 3), nil,
      Card(id: 2), nil, nil,
      Card(id: 15), Card(id: 16), nil,
    ]
    let result = Scoring.evaluate(cards)
    XCTAssertEqual(result.pairs, [[3, 6]])
    XCTAssertEqual(result.score, 8)
  }

  func testObservationHidesDownCardsAndPubliclyTracksReveals() {
    var game = Game(names: ["A", "B"], difficulties: [.easy, .hard])
    let hidden = game.observation()
    XCTAssertEqual(hidden.grids[0].compactMap { $0 }.count, 0)
    game.play(.stock)
    game.play(.replace(0))
    let view = game.observation()
    XCTAssertEqual(view.grids[0].compactMap { $0 }.count, 1)
    XCTAssertEqual(view.seen.count, 3)
  }
  func testRejectRequiresFlipAndFinalFinishesOnce() {
    var game = Game(names: ["A"], difficulties: [.easy])
    game.play(.stock)
    game.play(.reject)
    XCTAssertTrue(
      game.legal.contains(where: {
        if case .flip = $0 { return true }
        return false
      }))
    if case .flip(let i) = game.legal.first(where: {
      if case .flip = $0 { return true }
      return false
    })! {
      game.play(.flip(i))
    }
    for i in 0..<8 {
      game.play(.stock)
      game.play(.replace(i + 1))
    }
    XCTAssertTrue(game.finished)
    XCTAssertEqual(game.players[0].scores.count, 1)
  }
}
