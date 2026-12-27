import Foundation

// Each installation advances only its own counter. A higher move count alone
// cannot tell us whether two devices played different moves while offline.
struct SaveProgress: Codable, Equatable {
  var clock: [UUID: Int] = [:]
  var modified: Date?
  var game: Game?
  var pairs = 0
  var squares = 0

  func includes(_ other: SaveProgress) -> Bool {
    other.clock.allSatisfy { clock[$0.key, default: 0] >= $0.value }
  }

  mutating func resolve(with other: SaveProgress, takingRemote: Bool, writer: UUID) {
    let combined = clock.merging(other.clock, uniquingKeysWith: max)
    if takingRemote { self = other }
    clock = combined
    clock[writer, default: 0] += 1
  }
}

struct CloudChanges {
  var progress: [SaveProgress] = []
  var records: [Record] = []
  var deleted: Set<UUID> = []

  // Filter stale copies before presenting a choice, regardless of file order.
  func candidates(after local: SaveProgress) -> [SaveProgress] {
    var seen = Set<[UUID: Int]>()
    return progress.filter { item in
      seen.insert(item.clock).inserted && !local.includes(item)
        && !progress.contains { $0.includes(item) && !item.includes($0) }
    }
  }
}

extension Archive {
  var progress: SaveProgress {
    get {
      let complete = game?.hole == 9 && game?.finished == true
      return SaveProgress(
        clock: clock ?? [:], modified: progressDate, game: complete ? nil : game, pairs: pairs,
        squares: squares)
    }
    set {
      progressDate = newValue.modified
      clock = newValue.clock
      game = newValue.game
      pairs = newValue.pairs
      squares = newValue.squares
    }
  }

  mutating func advance(_ writer: UUID) {
    progressDate = Date()
    var next = clock ?? [:]
    next[writer, default: 0] += 1
    clock = next
  }

  // Return a conflicting save for the player to resolve. Never swap the board
  // from under a player when a delayed download finishes.
  mutating func mergeProgress(_ changes: CloudChanges, playing: Bool) -> SaveProgress? {
    let local = progress
    let options = changes.candidates(after: local)
    guard let other = options.first else { return nil }
    if local.game == nil && options.allSatisfy({ $0.game == nil }) {
      for option in options {
        clock = (clock ?? [:]).merging(option.clock, uniquingKeysWith: max)
      }
      return nil
    }
    if !playing && other.includes(local) {
      progress = other
      return options.dropFirst().first
    }
    return other
  }

  mutating func clearHistory() {
    deleted = (deleted ?? []).union(records.map(\.id))
    records.removeAll()
  }

  @discardableResult
  mutating func mergeHistory(_ changes: CloudChanges) -> Bool {
    let removed = (deleted ?? []).union(changes.deleted)
    var known = Set(records.map(\.id))
    let additions = changes.records.filter {
      !removed.contains($0.id) && known.insert($0.id).inserted
    }
    guard !additions.isEmpty || removed != (deleted ?? []) || !known.isDisjoint(with: removed)
    else { return false }
    deleted = removed
    records.removeAll { removed.contains($0.id) }
    records.append(contentsOf: additions)
    records.sort { $0.date == $1.date ? $0.id.uuidString < $1.id.uuidString : $0.date > $1.date }
    return true
  }
}
