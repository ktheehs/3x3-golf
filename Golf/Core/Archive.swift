import Foundation

struct Record: Codable, Identifiable {
  var id = UUID()
  var date = Date()
  var players: [Player]
  var pairs: Int
  var squares: Int
  var won: Bool { players.dropFirst().allSatisfy { $0.total > players[0].total } }
}

struct Archive: Codable {
  // Optional for archives saved before iCloud support.
  var progressDate: Date?
  var clock: [UUID: Int]?
  var deleted: Set<UUID>?
  var cloudAccount: Data?
  var game: Game?
  var records: [Record] = []
  var pairs = 0
  var squares = 0

  mutating func start(_ newGame: Game) {
    game = newGame
    pairs = 0
    squares = 0
  }

  mutating func play(_ move: Move) {
    guard var next = game, next.legal.contains(move) else { return }
    next.play(move)
    game = next
    if next.finished {
      let result = next.players[0].breakdown
      pairs += result.pairs.count
      squares += result.squares.count
      if next.hole == 9 {
        records.insert(Record(players: next.players, pairs: pairs, squares: squares), at: 0)
      }
    }
  }
}

extension Player {
  var breakdown: Breakdown { Scoring.evaluate(grid.map { $0.up ? $0.card : nil }) }
}
