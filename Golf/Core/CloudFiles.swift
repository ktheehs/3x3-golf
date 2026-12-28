import Foundation

enum CloudFiles {
  static let queue = DispatchQueue(label: "Golf.iCloud", qos: .utility)
  private static let files = FileManager.default

  struct Scan {
    var changes = CloudChanges()
    var pending = false
  }

  // The iCloud identity token is opaque. Trust the live token's class,
  // never a class name supplied by the saved archive.
  static func matchesAccount(_ account: Data, token: NSCoding & NSObjectProtocol) throws -> Bool {
    let tokenClass: AnyClass = type(of: token as AnyObject)
    guard (tokenClass as? NSSecureCoding.Type)?.supportsSecureCoding == true else {
      // FileManager guarantees NSCoding only. For a nonsecure token, fail
      // closed unless its encoding matches, without decoding arbitrary objects.
      return try NSKeyedArchiver.archivedData(
        withRootObject: token, requiringSecureCoding: false) == account
    }
    let saved = try NSKeyedUnarchiver.unarchivedObject(ofClasses: [tokenClass], from: account)
    return token.isEqual(saved)
  }

  #if canImport(Darwin)
    // Called on the serial queue. Only the installation owning a progress
    // file writes it. Scorecards and deletion markers are immutable.
    static func exchange(_ archive: Archive, writer: UUID, scan: Bool) throws -> Scan? {
      guard let account = archive.cloudAccount,
        let token = files.ubiquityIdentityToken,
        try matchesAccount(account, token: token),
        let root = files.url(forUbiquityContainerIdentifier: nil),
        token.isEqual(files.ubiquityIdentityToken)
      else { return nil }

      return try exchange(
        archive, writer: writer, scan: scan,
        in: root.appendingPathComponent("Saves-v1", isDirectory: true))
    }
  #endif

  static func exchange(_ archive: Archive, writer: UUID, scan: Bool, in folder: URL) throws -> Scan?
  {
    try files.createDirectory(at: folder, withIntermediateDirectories: true)
    func file(_ kind: String, _ id: UUID) -> URL {
      folder.appendingPathComponent("\(kind)-\(id.uuidString).json")
    }

    let encoder = JSONEncoder()
    for id in archive.deleted ?? [] {
      let marker = file("deleted", id)
      if !files.fileExists(atPath: marker.path) {
        try write(encoder.encode(id), to: marker)
      }
      let old = file("history", id)
      if files.fileExists(atPath: old.path) {
        try coordinate(old, deleting: true) { try files.removeItem(at: $0) }
      }
    }
    for record in archive.records {
      let url = file("history", record.id)
      if !files.fileExists(atPath: url.path)
        && !files.fileExists(atPath: file("deleted", record.id).path)
      {
        try write(encoder.encode(record), to: url)
      }
    }
    if archive.clock != nil {
      try write(encoder.encode(archive.progress), to: file("progress", writer))
    }
    guard scan else { return nil }

    var result = Scan()
    let known = Set(archive.records.map(\.id))
    let decoder = JSONDecoder()
    for url in try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
      let name = url.deletingPathExtension().lastPathComponent.split(separator: "-", maxSplits: 1)
      guard url.pathExtension == "json", name.count == 2, let id = UUID(uuidString: String(name[1]))
      else { continue }
      if name[0] == "deleted" {
        result.changes.deleted.insert(id)
        continue
      }
      let history = name[0] == "history"
      guard history ? !known.contains(id) : (name[0] == "progress" && id != writer) else {
        continue
      }
      do {
        guard let data = try read(url) else {
          result.pending = true
          continue
        }
        if history {
          let record = try decoder.decode(Record.self, from: data)
          if record.id == id && !record.players.isEmpty { result.changes.records.append(record) }
        } else {
          let progress = try decoder.decode(SaveProgress.self, from: data)
          guard !progress.clock.isEmpty,
            progress.clock.values.allSatisfy({ $0 > 0 && $0 < Int.max })
          else { continue }
          if let game = progress.game {
            guard game.players.indices.contains(game.current), (1...9).contains(game.hole),
              game.players.allSatisfy({ $0.grid.count == 9 })
            else { continue }
          }
          result.changes.progress.append(progress)
        }
      } catch {
        // A single unavailable or damaged file must not block other saves.
        result.pending = true
        NSLog("Golf iCloud read failed: %@", error.localizedDescription)
      }
    }
    return result
  }

  private static func read(_ url: URL) throws -> Data? {
    #if canImport(Darwin)
      let status = try url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
      if let value = status.ubiquitousItemDownloadingStatus, value != .current {
        try files.startDownloadingUbiquitousItem(at: url)
        return nil
      }
      var data: Data?
      var error: NSError?
      NSFileCoordinator(filePresenter: nil).coordinate(
        readingItemAt: url, options: [], error: &error
      ) {
        data = try? Data(contentsOf: $0)
      }
      if let error { throw error }
      guard let data else { throw CocoaError(.fileReadUnknown) }
      return data
    #else
      return try Data(contentsOf: url)
    #endif
  }

  private static func write(_ data: Data, to url: URL) throws {
    try coordinate(url, deleting: false) { try data.write(to: $0, options: .atomic) }
  }

  private static func coordinate(_ url: URL, deleting: Bool, action: (URL) throws -> Void) throws {
    #if canImport(Darwin)
      var error: NSError?
      var failure: Error?
      NSFileCoordinator(filePresenter: nil).coordinate(
        writingItemAt: url, options: deleting ? .forDeleting : .forReplacing, error: &error
      ) { target in
        do { try action(target) } catch { failure = error }
      }
      if let error { throw error }
      if let failure { throw failure }
    #else
      try action(url)
    #endif
  }
}
