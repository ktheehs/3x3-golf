import Foundation

struct Card: Codable, Sendable, Equatable, Hashable {
  var id: Int
  var rank: Int { id % 13 + 1 }
  var points: Int {
    switch rank {
    case 1: return 1
    case 11, 12: return 10
    case 13: return 0
    default: return rank
    }
  }
  var suit: String { ["♣", "♦", "♥", "♠"][(id / 13) % 4] }
}

struct Slot: Codable, Sendable, Equatable {
  var card: Card
  var up: Bool
}
enum Difficulty: String, Codable, CaseIterable, Sendable {
  case easy, medium, hard, extraHard = "extra hard"
}
struct Player: Codable, Sendable, Equatable {
  var name: String
  var difficulty: Difficulty
  var grid: [Slot]
  var scores: [Int]
  var total: Int { scores.reduce(0, +) }
}
enum Move: Codable, Sendable, Equatable {
  case stock, discardPile
  case replace(Int)
  case reject
  case flip(Int)
  case pass
}

struct AIObservation: Codable, Sendable, Equatable {
  var grids: [[Card?]]
  var totals: [Int]
  var current: Int
  var discard: [Card]
  var held: Card?
  var legal: [Move]
  var final: Bool
  var hole: Int
  var seen: [Card]
  var levels: [Difficulty] = []
}

struct Game: Codable, Sendable, Equatable {
  var players: [Player]
  var current: Int = 0
  var stock: [Card]
  var discard: [Card] = []
  var held: Card? = nil
  var final: Bool = false
  var hole: Int = 1
  var finished: Bool = false
  var seen: Set<Int> = []
  private var finalTurns: Set<Int> = []

  init(names: [String], difficulties: [Difficulty]) {
    let count = min(names.count, difficulties.count)
    players = (0..<count).map {
      Player(name: names[$0], difficulty: difficulties[$0], grid: [], scores: [])
    }
    var deck = (0..<104).map(Card.init(id:)).shuffled()
    for i in players.indices {
      players[i].grid = (0..<9).map { _ in Slot(card: deck.removeLast(), up: false) }
    }
    discard = [deck.removeLast()]
    stock = deck
  }

  /// Reconstruct a possible deal solely from public information. During final
  /// turns the engine exposes each completed hand, including the caller's.
  init(simulating view: AIObservation, unseen: [Card]) {
    var pool = unseen
    players = view.grids.enumerated().map { seat, grid in
      let slots = grid.map { Slot(card: $0 ?? pool.removeLast(), up: $0 != nil) }
      let level = view.levels.indices.contains(seat) ? view.levels[seat] : .medium
      return Player(name: "", difficulty: level, grid: slots, scores: [view.totals[seat]])
    }
    stock = pool
    current = view.current
    hole = view.hole
    discard = view.discard
    held = view.held
    heldFromStock = view.legal.contains(.reject)
    needsFlip = held == nil && !view.legal.contains(.stock) && !view.legal.contains(.discardPile)
    final = view.final
    if final {
      finalTurns = Set(players.indices.filter { players[$0].grid.allSatisfy(\.up) })
    }
  }

  var isAwaitingFinalDraw: Bool { final && !finished && held == nil }

  var legal: [Move] {
    guard !finished else { return [] }

    let hidden = players[current].grid.indices.filter { !players[current].grid[$0].up }
    if needsFlip {
      return hidden.map(Move.flip) + (hidden.count == 1 && !final ? [.pass] : [])
    }
    if held == nil { return [.stock, .discardPile] }
    var moves: [Move] = players[current].grid.indices.map(Move.replace)
    if heldFromStock { moves.append(.reject) }
    return moves
  }
  private var needsFlip = false
  private var heldFromStock = false

  mutating func play(_ move: Move) {
    guard legal.contains(move), !finished else { return }
    switch move {
    case .stock:
      refillIfNeeded()
      guard let c = stock.popLast() else { return }
      held = c
      heldFromStock = true
    case .discardPile:
      guard let c = discard.popLast() else { return }
      held = c
      heldFromStock = false
    case .replace(let i):
      guard let c = held, players[current].grid.indices.contains(i) else { return }
      discard.append(players[current].grid[i].card)
      players[current].grid[i] = Slot(card: c, up: true)
      seen.insert(c.id)
      held = nil
      heldFromStock = false
      endTurn()
    case .reject:
      guard let c = held else { return }
      discard.append(c)
      held = nil
      heldFromStock = false
      if final { endTurn() } else { needsFlip = true }
    case .flip(let i):
      guard players[current].grid.indices.contains(i), !players[current].grid[i].up else { return }
      players[current].grid[i].up = true
      seen.insert(players[current].grid[i].card.id)
      endTurn()
    case .pass: endTurn()
    }
  }

  mutating func nextHole() {
    guard finished, hole < 9 else { return }
    hole += 1
    finished = false
    final = false
    finalTurns.removeAll()
    seen.removeAll()
    held = nil
    heldFromStock = false
    needsFlip = false
    discard = []
    var deck = (0..<104).map(Card.init(id:)).shuffled()
    for i in players.indices {
      players[i].grid = (0..<9).map { _ in Slot(card: deck.removeLast(), up: false) }
    }
    discard = [deck.removeLast()]
    stock = deck
    current = (hole - 1) % players.count
  }

  func observation() -> AIObservation {
    let grids = players.map { $0.grid.map { $0.up ? $0.card : nil } }
    let publicIDs = seen.union(discard.map(\.id)).union(
      players.flatMap { $0.grid.filter(\.up).map { $0.card.id } })
    return AIObservation(
      grids: grids, totals: players.map(\.total), current: current, discard: discard, held: held,
      legal: legal, final: final, hole: hole, seen: publicIDs.sorted().map(Card.init(id:)),
      levels: players.map(\.difficulty))
  }

  private mutating func refillIfNeeded() {
    if stock.isEmpty && discard.count > 1 {
      let top = discard.removeLast()
      stock = discard.shuffled()
      discard = [top]
      seen.removeAll()
    }
  }
  private mutating func endTurn() {
    needsFlip = false
    if final {
      for i in players[current].grid.indices { players[current].grid[i].up = true }
    }
    if !final && players[current].grid.allSatisfy(\.up) {
      final = true
      finalTurns = [current]
    } else if final {
      finalTurns.insert(current)
    }
    if final && finalTurns.count >= players.count {
      for p in players.indices {
        for i in players[p].grid.indices {
          players[p].grid[i].up = true
          seen.insert(players[p].grid[i].card.id)
        }
      }
      let scores = players.map { Scoring.evaluate($0.grid.map { $0.card }).score }
      for i in players.indices { players[i].scores.append(scores[i]) }
      finished = true
      held = nil
      return
    }
    current = (current + 1) % max(players.count, 1)
  }
}

struct Breakdown: Codable, Sendable, Equatable {
  var score: Int
  var pairs: [[Int]]
  var squares: [[Int]]
}
enum Scoring {
  static func evaluate(_ cards: [Card?]) -> Breakdown {
    guard cards.count == 9 else {
      return Breakdown(score: cards.compactMap { $0?.points }.reduce(0, +), pairs: [], squares: [])
    }
    let score = cards.compactMap { $0?.points }.reduce(0, +)
    var pairs: [[Int]] = []
    var squares: [[Int]] = []
    var covered = Set<Int>()
    for r in 0..<2 {
      for c in 0..<2 {
        let x = [r * 3 + c, r * 3 + c + 1, (r + 1) * 3 + c, (r + 1) * 3 + c + 1]
        if let rank = cards[x[0]]?.rank, x.allSatisfy({ cards[$0]?.rank == rank }) {
          squares.append(x)
        }
      }
    }
    var best = Breakdown(score: score, pairs: [], squares: [])
    // All possible squares share the center. Compare each against pairs alone.
    for square in [[]] + squares {
      covered = Set(square)
      pairs = []
      var value = score
      if !square.isEmpty {
        value -= 10 + square.reduce(0) { $0 + (cards[$1]?.points ?? 0) }
      }
      for col in 0..<3 {
        var row = 0
        while row < 3 {
          let ix = row * 3 + col
          guard !covered.contains(ix), let rank = cards[ix]?.rank else {
            row += 1
            continue
          }
          var end = row + 1
          while end < 3 && !covered.contains(end * 3 + col) && cards[end * 3 + col]?.rank == rank {
            end += 1
          }
          if end - row >= 2 {
            let group = (row..<end).map { $0 * 3 + col }
            pairs.append(group)
            covered.formUnion(group)
            value -= cards[ix]!.points * group.count
          }
          row = end
        }
      }
      if value <= best.score {
        best = Breakdown(score: value, pairs: pairs, squares: square.isEmpty ? [] : [square])
      }
    }
    return best
  }
}
