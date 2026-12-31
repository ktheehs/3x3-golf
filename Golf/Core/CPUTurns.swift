import Foundation

enum CPUTurns {
  // One task drives consecutive CPU actions, including draws, placements and
  // flips. Saving history or other metadata shouldn't restart a decision.
  @MainActor static func run(
    speed: Double, currentGame: () -> Game?, apply: (Move) -> Void,
    choose: @MainActor (AIObservation, Difficulty) async -> Move = { view, level in
      // A child task computes off the main actor and inherits cancellation.
      async let move = AI.choose(view, level: level)
      return await move
    }
  ) async {
    while !Task.isCancelled, let game = currentGame(), !game.finished, game.current != 0 {
      // Leave time to read the final-draw cue even at the fastest AI speed.
      let delay = game.isAwaitingFinalDraw ? max(speed, 0.9) : speed
      do {
        try await Task.sleep(for: .seconds(delay))
      } catch { return }
      guard !Task.isCancelled, currentGame() == game else { continue }

      let move = await choose(game.observation(), game.players[game.current].difficulty)
      // A pause or a different board may have arrived during either await.
      // Validate and commit together on the main actor.
      guard !Task.isCancelled, currentGame() == game else { continue }
      apply(move)
    }
  }
}
