import XCTest

@testable import GolfCore

final class SyncTests: XCTestCase {
  private let a = UUID()
  private let b = UUID()
  private let game = Game(names: ["Me", "Bot"], difficulties: [.easy, .hard])

  func testSavedAccountAcceptsOnlyMatchingIdentity() throws {
    let token = NSUUID()
    let data = try NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false)
    let same = try XCTUnwrap(NSUUID(uuidString: token.uuidString))
    XCTAssertTrue(try CloudFiles.matchesAccount(data, token: same))
    XCTAssertFalse(try CloudFiles.matchesAccount(data, token: NSUUID()))
    XCTAssertThrowsError(try CloudFiles.matchesAccount(Data(), token: token))
  }

  func testLegacyArchiveAndRoundTrip() throws {
    var old = try JSONDecoder().decode(
      Archive.self,
      from: Data(
        #"{"records":[],"pairs":3,"squares":2}"#.utf8))
    XCTAssertNil(old.clock)
    old.game = game
    old.advance(a)
    let copy = try JSONDecoder().decode(Archive.self, from: JSONEncoder().encode(old))
    XCTAssertEqual(copy.progress, old.progress)
    XCTAssertEqual(copy.progress.pairs, 3)
    XCTAssertEqual(copy.progress.squares, 2)
  }

  func testOnlyLatestProgressOfferedIncludingMirroredCopies() {
    let first = SaveProgress(clock: [a: 1], game: game)
    let next = SaveProgress(clock: [a: 1, b: 1], game: game)
    let cloud = CloudChanges(progress: [first, next, next])
    XCTAssertEqual(cloud.candidates(after: SaveProgress()), [next])
    XCTAssertTrue(cloud.candidates(after: next).isEmpty)
  }

  func testDivergenceAndBothResolutions() {
    let local = SaveProgress(clock: [a: 12], game: game, pairs: 1)
    let remote = SaveProgress(clock: [a: 10, b: 1], game: game, pairs: 2)
    XCTAssertFalse(local.includes(remote))
    XCTAssertFalse(remote.includes(local))
    for takeRemote in [true, false] {
      var chosen = local
      chosen.resolve(with: remote, takingRemote: takeRemote, writer: a)
      XCTAssertEqual(chosen.pairs, takeRemote ? 2 : 1)
      XCTAssertEqual(chosen.clock, [a: 13, b: 1])
      XCTAssertTrue(CloudChanges(progress: [local, remote]).candidates(after: chosen).isEmpty)
    }
  }

  func testCompletedGameDoesNotReopen() {
    var archive = Archive()
    archive.start(game)
    archive.advance(a)
    let playing = archive.progress
    archive.game?.hole = 9
    archive.game?.finished = true
    archive.advance(b)
    XCTAssertNil(archive.progress.game)
    XCTAssertTrue(archive.progress.includes(playing))
    XCTAssertNotNil(archive.game)
  }

  func testHistoryMergeAndOfflineDeletion() {
    let older = Record(date: .distantPast, players: game.players, pairs: 1, squares: 2)
    let newer = Record(players: game.players, pairs: 0, squares: 0)
    var phone = Archive()
    phone.records = [older]
    var tablet = phone
    phone.clearHistory()
    let changes = CloudChanges(records: [older, newer, newer])
    XCTAssertTrue(tablet.mergeHistory(changes))
    XCTAssertEqual(tablet.records.map(\.id), [newer.id, older.id])
    XCTAssertTrue(tablet.mergeHistory(CloudChanges(deleted: phone.deleted!)))
    XCTAssertFalse(tablet.mergeHistory(changes))
    XCTAssertTrue(phone.mergeHistory(changes))
    XCTAssertEqual(tablet.records.map(\.id), [newer.id])
    XCTAssertEqual(phone.records.map(\.id), [newer.id])
  }

  func testFileExchangeWithOfflineDevice() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    func exchange(_ archive: Archive, _ writer: UUID) throws -> CloudChanges {
      try XCTUnwrap(CloudFiles.exchange(archive, writer: writer, scan: true, in: folder)).changes
    }
    var phone = Archive()
    phone.start(game)
    phone.play(.stock)
    phone.advance(a)
    let score = Record(players: game.players, pairs: 1, squares: 0)
    phone.records = [score]
    _ = try exchange(phone, a)
    var tablet = Archive()
    let initial = try exchange(tablet, b)
    tablet.progress = try XCTUnwrap(initial.progress.first)
    XCTAssertEqual(tablet.game, phone.game)
    XCTAssertTrue(tablet.mergeHistory(initial))
    XCTAssertEqual(tablet.records.first?.id, score.id)

    phone.clearHistory()
    _ = try exchange(phone, a)
    tablet.play(.replace(0))
    tablet.advance(b)
    let incoming = try exchange(tablet, b)
    XCTAssertTrue(tablet.mergeHistory(incoming))
    XCTAssertTrue(tablet.records.isEmpty)
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath:
          folder.appendingPathComponent("history-\(score.id.uuidString).json").path))
    let updated = try exchange(phone, a)
    XCTAssertEqual(updated.candidates(after: phone.progress), [tablet.progress])
    XCTAssertTrue(updated.records.isEmpty)
  }

  func testDelayedSyncProtectsLiveBoard() {
    var archive = Archive()
    archive.start(game)
    archive.advance(a)
    var remote = archive
    remote.play(.stock)
    remote.advance(b)
    let changes = CloudChanges(progress: [remote.progress])
    XCTAssertEqual(archive.mergeProgress(changes, playing: true), remote.progress)
    XCTAssertEqual(archive.game, game)
    XCTAssertNil(archive.mergeProgress(changes, playing: false))
    XCTAssertEqual(archive.game, remote.game)
  }

  func testIndependentCompletionsMergeWithoutPrompt() {
    var archive = Archive()
    archive.advance(a)
    let changes = CloudChanges(progress: [SaveProgress(clock: [b: 1])])
    XCTAssertNil(archive.mergeProgress(changes, playing: false))
    XCTAssertEqual(archive.clock, [a: 1, b: 1])
  }
}
