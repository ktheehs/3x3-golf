import Foundation

enum ExtraHard {
  typealias Candidate = (move: Move, value: Double)

  static func choose(_ view: AIObservation, candidates: [Candidate]) -> Move {
    // Keep rejection available even when several placements look attractive.
    let ranked = candidates.sorted { $0.value < $1.value }
    var options = Array(ranked.prefix(3))
    if let reject = ranked.dropFirst(3).first(where: { $0.move == .reject }) {
      options.append(reject)
    }
    guard options.count > 1 else { return options[0].move }

    let known = Set(
      view.seen + view.discard + view.grids.flatMap { $0.compactMap { $0 } }
        + [view.held].compactMap { $0 })
    let unseen = (0..<104).map(Card.init(id:)).filter { !known.contains($0) }
    let me = view.current
    let rival = view.totals.indices.filter { $0 != me }.map { view.totals[$0] }.min()
    let deficit = view.totals[me] - (rival ?? view.totals[me])
    // Rotate cautious, balanced and aggressive play by seat. Late standings
    // matter more than style, especially when chasing the leader.
    let style = Double(me % 3 - 1)
    let pressure = Double(max(0, view.hole - 6)) / 3
    let risk = 0.05 * style + pressure * max(-0.25, min(0.25, Double(deficit) / 50))
    let samples = view.hole >= 7 || view.final ? 24 : 12
    var sums = options.map { _ in 0.0 }
    var squares = sums
    var rng = SystemRandomNumberGenerator()
    for _ in 0..<samples {
      if Task.isCancelled { return options[0].move }
      // Compare all options on the same hypothetical deal.
      let deal = Game(simulating: view, unseen: unseen.shuffled(using: &rng))
      for i in options.indices {
        var game = deal
        game.play(options[i].move)
        // Finish this turn, play through the table and take one follow-up
        // turn if allowed. A final round can end before we get back.
        if !game.finished && game.current == me { finishTurn(&game) }
        for _ in 1..<game.players.count {
          if game.finished || game.current == me { break }
          finishTurn(&game)
        }
        if !game.finished && game.current == me { finishTurn(&game) }
        let loss = evaluate(game, me: me, pressure: pressure)
        sums[i] += loss
        squares[i] += loss * loss
      }
    }

    let costs = options.indices.map { i -> Double in
      let mean = sums[i] / Double(samples)
      let deviation = sqrt(max(0, squares[i] / Double(samples) - mean * mean))
      // Blend the rollout with Hard's immediate estimate to limit sampling noise.
      return mean - risk * deviation + 0.55 * options[i].value
    }
    let best = costs.min()!
    let close = options.indices.filter { costs[$0] <= best + 0.15 }
    return options[close.randomElement(using: &rng)!].move
  }

  private static func finishTurn(_ game: inout Game) {
    let seat = game.current
    // Model Easy exactly and use Medium as a fast approximation for other
    // players. Each simulated decision sees only that player's observation.
    let level: Difficulty = game.players[seat].difficulty == .easy ? .easy : .medium
    for _ in 0..<3 {
      if game.finished || game.current != seat { break }
      game.play(AI.choose(game.observation(), level: level))
    }
  }

  private static func evaluate(_ game: Game, me: Int, pressure: Double) -> Double {
    let totals = game.players.map { player in
      player.total + (game.finished ? 0 : Scoring.evaluate(player.grid.map { $0.card }).score)
    }
    let rivals = totals.indices.filter { $0 != me }.map { totals[$0] }
    guard let leader = rivals.min() else { return Double(totals[me]) }
    let average = Double(rivals.reduce(0, +)) / Double(rivals.count)
    let weight = 0.3 + pressure * 0.6
    return Double(totals[me]) - weight * Double(leader) - (1 - weight) * average
  }
}
