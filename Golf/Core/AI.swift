import Foundation

/// A lightweight, information-set player. It only uses cards that are public in
/// the observation; hidden cards are represented by their remaining-rank odds.
enum AI {
  static func choose(_ view: AIObservation, level: Difficulty) -> Move {
    let legal = view.legal
    guard !legal.isEmpty else { return .pass }
    if level == .easy { return easyChoice(view, legal) }

    let strategy: Difficulty = level == .extraHard ? .hard : level
    let grid = view.grids[view.current]
    let seenIDs = Set(view.seen.map(\.id) + [view.held?.id].compactMap { $0 })
    var remaining = Array(repeating: 0, count: 14)
    for id in 0..<104 {
      let card = Card(id: id)
      if !seenIDs.contains(id) { remaining[card.rank] += 1 }
    }
    let unknown = max(1, grid.filter { $0 == nil }.count)
    let average = expectedCardValue(remaining: remaining, count: unknown)
    let base =
      strategy == .hard
      ? sampledGridValue(grid, remaining: remaining) : estimateGrid(grid, average: average)

    var candidates: [(move: Move, value: Double)] = []
    var best = legal[0]
    var bestValue = Double.infinity
    for move in legal {
      let value = moveValue(
        move, view: view, grid: grid, base: base,
        average: average, remaining: remaining, level: strategy)
      if level == .extraHard { candidates.append((move, value)) }
      if value < bestValue {
        bestValue = value
        best = move
      }
    }
    if level == .extraHard {
      return ExtraHard.choose(view, candidates: candidates)
    }
    return best
  }

  private static func easyChoice(_ view: AIObservation, _ legal: [Move]) -> Move {
    if let held = view.held {
      let grid = view.grids[view.current]
      let targets = legal.compactMap { move -> (Int, Double)? in
        guard case .replace(let i) = move, i >= 0, i < grid.count else { return nil }
        return (i, grid[i].map { Double($0.points) } ?? 5.5)
      }
      if let target = targets.max(by: { $0.1 < $1.1 }), target.1 > Double(held.points) {
        return .replace(target.0)
      }
      return legal.contains(.reject) ? .reject : (legal.first ?? .pass)
    }
    return legal.first(where: {
      if case .flip = $0 { return true }
      return false
    }) ?? legal[0]
  }

  private static func moveValue(
    _ move: Move, view: AIObservation, grid: [Card?], base: Double,
    average: Double, remaining: [Int], level: Difficulty
  ) -> Double {
    let myTotal = view.totals.indices.contains(view.current) ? view.totals[view.current] : 0
    let bestOther =
      view.totals.enumerated().filter { $0.offset != view.current }.map(\.element).min() ?? myTotal
    let trailing = myTotal > bestOther
    switch move {
    case .stock:
      // Drawing is a choice point; slight preference for seeing a fresh card.
      let expectedGain = level == .hard ? (view.final ? 1.7 : 2.3) : 1.0
      return base - expectedGain
    case .discardPile:
      guard let card = view.discard.last else { return base + 1 }
      return replacingBest(
        card, grid: grid, base: base, average: average,
        remaining: remaining, level: level, view: view)
    case .replace(let index):
      guard let held = view.held else { return base + 1 }
      return replacementValue(
        held, at: index, grid: grid, base: base, average: average,
        remaining: remaining, level: level, view: view)
    case .reject:
      return base + 0.05
    case .flip(let index):
      guard index >= 0, index < grid.count else { return base + 1 }
      let estimate = grid[index].map { Double($0.points) } ?? average
      // Revealing a hidden card improves information, with small value for future decisions.
      return base + (level == .hard ? -0.12 : -0.04) + estimate * 0.015
    case .pass:
      // A leader protects their score late; a trailing player benefits from another chance.
      let rivals = view.grids.indices.filter { $0 != view.current }
      let bestRival = rivals.map { estimateGrid(view.grids[$0], average: average) }.min() ?? base
      let margin = trailing && view.hole >= 7 ? 0.0 : 3.0
      let canImprove = grid.contains { ($0?.points ?? 0) >= 6 }
      return base + (canImprove && base > bestRival + margin ? -1 : 1)
    }
  }

  private static func replacingBest(
    _ card: Card, grid: [Card?], base: Double, average: Double,
    remaining: [Int], level: Difficulty, view: AIObservation
  ) -> Double {
    guard !grid.isEmpty else { return base + 1 }
    var values: [Double] = []
    for i in grid.indices {
      values.append(
        replacementValue(
          card, at: i, grid: grid, base: base,
          average: average, remaining: remaining,
          level: level, view: view))
    }
    return values.min() ?? base + 1
  }

  private static func replacementValue(
    _ card: Card, at index: Int, grid: [Card?], base: Double,
    average: Double, remaining: [Int], level: Difficulty, view: AIObservation
  ) -> Double {
    guard index >= 0, index < grid.count else { return base + 1 }
    var changed = grid
    changed[index] = card
    var next =
      level == .hard
      ? sampledGridValue(changed, remaining: remaining) : estimateGrid(changed, average: average)
    if let old = grid[index] {
      next += 0.65
      if level == .hard && !view.final && view.grids.count > 1 {
        let rival = view.grids[(view.current + 1) % view.grids.count]
        let before = estimateGrid(rival, average: average)
        var gain = 0.0
        for i in rival.indices {
          var candidate = rival
          candidate[i] = old
          gain = max(gain, before - estimateGrid(candidate, average: average))
        }
        next += min(3, gain * 0.16)
      }
    } else if !view.final {
      next -= 0.4
    }
    // Reward completing a vertical rank pair/triple or a 2x2 square.
    let completes = patternBonus(card: card, index: index, grid: grid)
    next -= completes * (level == .hard ? 0.55 : 0.3)
    next -= threatAdjustment(card: card, view: view, level: level)
    return next
  }

  /// Deterministic Monte Carlo uses a common sample set for each candidate,
  /// estimating scores across the hidden positions without peeking at them.
  private static func sampledGridValue(_ grid: [Card?], remaining: [Int]) -> Double {
    let samples = 24
    var total = 0.0
    for sample in 0..<samples {
      var pool: [Int] = []
      for rank in 1...13 { pool += Array(repeating: rank, count: remaining[rank]) }
      var state: UInt64 = 0x9E37_79B9_7F4A_7C15 &+ UInt64(sample + 1)

      var cards = grid
      for i in cards.indices where cards[i] == nil {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        guard !pool.isEmpty else {
          cards[i] = Card(id: 12)
          continue
        }
        let choice = Int((state >> 16) % UInt64(pool.count))
        cards[i] = Card(id: pool.remove(at: choice) - 1)
      }
      total += Double(Scoring.evaluate(cards).score)
    }
    return total / Double(samples)
  }

  private static func estimateGrid(_ grid: [Card?], average: Double) -> Double {
    Double(Scoring.evaluate(grid).score) + Double(grid.filter { $0 == nil }.count) * average
  }

  private static func patternBonus(card: Card, index: Int, grid: [Card?]) -> Double {
    let row = index / 3
    let col = index % 3
    var bonus = 0.0
    let vertical = (0..<3).filter { abs($0 - row) == 1 }.compactMap { grid[$0 * 3 + col] }
    if vertical.count == 2 && vertical.allSatisfy({ $0.rank == card.rank }) {
      bonus += 1.5
    } else if vertical.contains(where: { $0.rank == card.rank }) {
      bonus += 0.35
    }
    for r in max(0, row - 1)...min(1, row) {
      for c in max(0, col - 1)...min(1, col) {
        let ix = [r * 3 + c, r * 3 + c + 1, (r + 1) * 3 + c, (r + 1) * 3 + c + 1].filter {
          $0 != index
        }
        if ix.count == 3 && ix.allSatisfy({ grid[$0]?.rank == card.rank }) { bonus += 2.5 }
      }
    }
    return bonus
  }

  private static func threatAdjustment(card: Card, view: AIObservation, level: Difficulty) -> Double {
    guard level == .hard else { return 0 }
    var threat = 0.0
    for (player, grid) in view.grids.enumerated() where player != view.current {
      let count = grid.compactMap { $0 }.filter { $0.rank == card.rank }.count
      threat += Double(count) * (view.final ? 0.12 : 0.04)
    }
    return threat
  }

  private static func expectedCardValue(remaining: [Int], count _: Int) -> Double {
    let total = remaining.reduce(0, +)
    guard total > 0 else { return 5.5 }
    var sum = 0.0
    for rank in 1...13 {
      let points = Card(id: rank - 1).points
      sum += Double(remaining[rank] * points)
    }
    return sum / Double(total)
  }
}
