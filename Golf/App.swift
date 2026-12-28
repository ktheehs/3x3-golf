import AVFoundation
import SwiftData
import SwiftUI
import UIKit

@Model final class Save {
  var data: Data
  init(data: Data) { self.data = data }
}

@main struct GolfApp: App {
  @AppStorage("appearance") private var appearance = Appearance.system
  private let store = Result {
    let name = ProcessInfo.processInfo.arguments.contains("-GolfUITest") ? "UITests" : "Golf"
    return try ModelContainer(
      for: Save.self, configurations: ModelConfiguration(name, cloudKitDatabase: .none))
  }
  var body: some Scene {
    WindowGroup {
      switch store {
      case .success(let container):
        Clubhouse()
          .preferredColorScheme(appearance.colorScheme)
          .tint(Color.accent)
          .modelContainer(container)
      case .failure(let error):
        ContentUnavailableView(
          "Couldn’t open saved games", systemImage: "externaldrive.badge.exclamationmark",
          description: Text(error.localizedDescription)
        )
        .preferredColorScheme(appearance.colorScheme)
      }
    }
  }
}

enum Appearance: String, CaseIterable, Identifiable {
  case system, light, dark
  var id: String { rawValue }
  var label: String { rawValue.capitalized }
  var colorScheme: ColorScheme? {
    switch self {
    case .system: nil
    case .light: .light
    case .dark: .dark
    }
  }
}

enum Page { case home, setup, table, history, stats }
enum Panel: String, Identifiable {
  case settings, rules, scores, pause
  var id: String { rawValue }
}

struct Clubhouse: View {
  @Environment(\.modelContext) private var context
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduce
  @AppStorage("appearance") private var appearance = Appearance.system
  @AppStorage("sounds") private var sounds = true
  @AppStorage("haptics") private var haptics = true
  @AppStorage("speed") private var speed = 0.55
  @State private var audioPlayers: [String: AVAudioPlayer] = [:]
  @State private var archive = Archive()
  @State private var save: Save?
  @State private var loaded = false
  @State private var error: String?
  @State private var page = Page.home
  @State private var panel: Panel?
  @State private var revision = 0
  @State private var revealing = false
  @State private var conflict: SaveProgress?
  @State private var upload: Task<Void, Never>?
  @State private var retry: Task<Void, Never>?

  private static let writer: UUID = {
    // A restored backup on another device must use a different writer.
    let key = "writer-" + (UIDevice.current.identifierForVendor?.uuidString ?? "local")
    if let value = UserDefaults.standard.string(forKey: key), let id = UUID(uuidString: value) {
      return id
    }
    let id = UUID()
    UserDefaults.standard.set(id.uuidString, forKey: key)
    return id
  }()

  var body: some View {
    ZStack {
      Color.canvas.ignoresSafeArea()
      switch page {
      case .home:
        Home(game: archive.game, page: $page, panel: $panel)
      case .setup:
        Setup(existing: archive.game != nil, back: home, start: start)
      case .history, .stats:
        Records(records: archive.records, stats: page == .stats, back: home)
      case .table:
        if let game = archive.game {
          if game.finished && !revealing {
            Results(game: game, records: archive.records, home: home, scores: { panel = .scores }) {
              if game.hole == 9 {
                start(
                  Game(
                    names: game.players.map(\.name), difficulties: game.players.map(\.difficulty)))
              } else {
                archive.game?.nextHole()
                saveMove()
                sound("deal")
              }
            }
          } else {
            Table(
              game: game, play: { if game.current == 0 { apply($0) } },
              menu: { panel = .pause }, scores: { panel = .scores })
          }
        }
      }
    }
    .disabled(!loaded)
    .task(id: revealing) {
      if revealing {
        try? await Task.sleep(for: .seconds(reduce ? 0.2 : 1.3))
        if !Task.isCancelled { revealing = false }
      }
    }
    .onAppear { if !loaded { restore() } }
    .sheet(item: $panel, onDismiss: { sync() }) { item in
      NavigationStack {
        Group {
          switch item {
          case .rules: Rules()
          case .scores: if let game = archive.game { Scorecard(players: game.players) }
          case .settings:
            SettingsView(reset: {
              archive.clearHistory()
              persist()
            })
          case .pause:
            List {
              Section {
                Button("Resume") { panel = nil }
                NavigationLink("Rules") { Rules() }
                NavigationLink("Settings") {
                  SettingsView(reset: {
                    archive.clearHistory()
                    persist()
                  })
                }
                Button("Save and return home") {
                  panel = nil
                  home()
                }
              }
              .listRowBackground(Color.groupedSurface)
            }
            .scrollContentBackground(.hidden)
            .background(Color.canvas)
            .navigationTitle("Game paused")
          }
        }.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { panel = nil } } }
      }
      .tint(Color.accent)
      .preferredColorScheme(appearance.colorScheme)
    }
    .alert(
      "Save unavailable",
      isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })
    ) {
      Button("Retry") { if loaded { persist() } else { restore() } }
    } message: {
      Text(error ?? "")
    }
    .alert(
      "Choose a saved game",
      isPresented: Binding(
        get: { conflict != nil }, set: { if !$0 { conflict = nil } }
      ), presenting: conflict
    ) { other in
      Button("Keep this device") { resolve(other, remote: false) }
      Button("Use iCloud") { resolve(other, remote: true) }
      Button("Decide later", role: .cancel) {}
    } message: { other in
      Text(
        "This device: \(summary(archive.progress)). iCloud: \(summary(other)). Only the chosen game will remain active. Completed scorecards are kept."
      )
    }
    .onChange(of: phase) { _, state in
      guard loaded else { return }
      if state == .active { sync() } else { persist() }
    }
    .task(id: canThink ? revision : -1) {
      guard canThink, let game = archive.game else { return }
      let stamp = revision
      // Leave time to read the final-draw cue even at the fastest AI speed.
      let delay = game.isAwaitingFinalDraw ? max(speed, 0.9) : speed
      try? await Task.sleep(for: .seconds(delay))
      guard !Task.isCancelled else { return }
      let view = game.observation()
      let level = game.players[game.current].difficulty
      let move = await Task.detached { AI.choose(view, level: level) }.value
      if !Task.isCancelled && stamp == revision && canThink { apply(move) }
    }
  }

  private var canThink: Bool {
    page == .table && phase == .active && panel == nil && error == nil && conflict == nil
      && archive.game?.finished == false && archive.game?.current != 0
  }

  private func restore() {
    do {
      save = try context.fetch(FetchDescriptor<Save>()).first
      if let save { archive = try JSONDecoder().decode(Archive.self, from: save.data) }
      loaded = true
      if archive.clock == nil && archive.game != nil {
        archive.advance(Self.writer)
        guard storeLocal() else { return }
      }
      sync()
    } catch { self.error = error.localizedDescription }
  }

  private func saveMove() {
    archive.advance(Self.writer)
    persist(debounce: archive.game?.finished == false)
  }

  private func persist(debounce: Bool = false) {
    guard storeLocal() else { return }
    upload?.cancel()
    if debounce {
      upload = Task {
        try? await Task.sleep(for: .seconds(1))
        if !Task.isCancelled { sync(scan: false, progressOnly: true) }
      }
    } else {
      sync(scan: false)
    }
  }

  private func storeLocal() -> Bool {
    revision += 1
    do {
      let data = try JSONEncoder().encode(archive)
      if let save {
        save.data = data
      } else {
        let row = Save(data: data)
        context.insert(row)
        save = row
      }
      try context.save()
      return true
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }

  private func sync(scan: Bool = true, progressOnly: Bool = false, retries: Int = 3) {
    guard loaded, !ProcessInfo.processInfo.arguments.contains("-GolfUITest"),
      let token = FileManager.default.ubiquityIdentityToken
    else { return }
    if archive.cloudAccount == nil {
      archive.cloudAccount = try? NSKeyedArchiver.archivedData(
        withRootObject: token, requiringSecureCoding: false)
      guard archive.cloudAccount != nil, storeLocal() else { return }
    }
    if scan { retry?.cancel() }
    var snapshot = archive
    if progressOnly {
      snapshot.records = []
      snapshot.deleted = nil
    }
    let outbound = snapshot
    let writer = Self.writer
    CloudFiles.queue.async {
      do {
        guard let result = try CloudFiles.exchange(outbound, writer: writer, scan: scan)
        else { return }
        DispatchQueue.main.async {
          guard token.isEqual(FileManager.default.ubiquityIdentityToken) else { return }
          receive(result.changes)
          if result.pending && retries > 0 {
            retry?.cancel()
            retry = Task {
              try? await Task.sleep(for: .seconds(3))
              if !Task.isCancelled && phase == .active { sync(retries: retries - 1) }
            }
          }
        }
      } catch {
        NSLog("Golf iCloud sync failed: %@", error.localizedDescription)
      }
    }
  }

  private func receive(_ changes: CloudChanges) {
    guard phase == .active, error == nil, conflict == nil, panel == nil else { return }
    // Results uses the first scorecard for the just-completed game.
    if page == .table && archive.game?.finished == true { return }
    let historyChanged = archive.mergeHistory(changes)
    let previous = archive.clock
    conflict = archive.mergeProgress(changes, playing: page == .table || page == .setup)
    if historyChanged || previous != archive.clock { _ = storeLocal() }
  }

  private func summary(_ state: SaveProgress) -> String {
    guard let game = state.game else { return "no active game" }
    let date = state.modified.map { $0.formatted(date: .abbreviated, time: .standard) } ?? ""
    return "hole \(game.hole), \(game.players.count) players, \(date)"
  }

  private func resolve(_ other: SaveProgress, remote: Bool) {
    archive.progress.resolve(with: other, takingRemote: remote, writer: Self.writer)
    if remote { page = .home }
    conflict = nil
    if storeLocal() { sync() }
  }

  private func home() {
    if archive.game?.finished == true && archive.game?.hole == 9 {
      archive.game = nil
      persist()
    }
    page = .home
    sync()
  }

  private func start(_ game: Game) {
    archive.start(game)
    saveMove()
    page = .table
    sound("deal")
  }

  private func apply(_ move: Move) {
    guard let before = archive.game, before.legal.contains(move) else { return }
    withAnimation(reduce ? nil : .easeInOut(duration: 0.25)) { archive.play(move) }
    saveMove()
    guard let after = archive.game else { return }
    if after.finished {
      revealing = true
      sound(after.hole == 9 && archive.records.first?.won == true ? "win" : "finish")
    } else if before.current == 0 {
      let old = before.players[0].breakdown
      let new = after.players[0].breakdown
      if new.squares.count > old.squares.count {
        sound("square")
      } else if new.pairs.count > old.pairs.count {
        sound("pair")
      } else {
        sound(after.held == nil ? "place" : "draw")
      }
      if haptics {
        if new.pairs.count > old.pairs.count || new.squares.count > old.squares.count {
          UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else {
          UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
      }
    } else {
      sound(after.held == nil ? "place" : "draw")
    }
  }

  private func sound(_ name: String) {
    guard sounds else { return }
    let player: AVAudioPlayer
    if let cached = audioPlayers[name] {
      player = cached
    } else {
      guard let url = Bundle.main.url(forResource: name, withExtension: "wav"),
        let created = try? AVAudioPlayer(contentsOf: url)
      else { return }
      try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
      created.prepareToPlay()
      audioPlayers[name] = created
      player = created
    }
    player.currentTime = 0
    player.play()
  }
}
