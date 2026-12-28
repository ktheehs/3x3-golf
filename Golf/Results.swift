import SwiftUI

struct Results: View {
  let game: Game
  let records: [Record]
  let home: () -> Void
  let scores: () -> Void
  let next: () -> Void
  @AppStorage("contrast") private var contrast = false
  @AppStorage("alternate") private var alternate = false
  @State private var index = 0
  @Environment(\.dynamicTypeSize) private var typeSize
  private var last: Bool { game.hole == 9 }
  private var winners: String {
    let low = game.players.map(\.total).min()
    let names = game.players.filter { $0.total == low }.map(\.name)
    if names.count > 1 { return names.joined(separator: " & ") + " tie for first" }
    return game.players[0].total == low ? "You win!" : names.joined() + " wins"
  }
  var body: some View {
    GeometryReader { geometry in
      let wide = geometry.size.width >= 720 && !typeSize.isAccessibilitySize
      let columns =
        wide
        ? AnyLayout(HStackLayout(alignment: .top, spacing: 36))
        : AnyLayout(VStackLayout(spacing: 16))
      ScrollView {
        VStack(spacing: 16) {
          HStack {
            Button("Home", action: home)
            Spacer()
            Button("Scorecard", action: scores)
          }
          columns {
            standings.frame(maxWidth: .infinity)
            breakdown.frame(maxWidth: .infinity)
          }
          Button(last ? "Return home" : "Save and return home", action: home)
        }
        .frame(maxWidth: wide ? 960 : 480)
        .padding(22)
        .frame(maxWidth: .infinity)
      }
    }
    .foregroundStyle(Color.ink)
  }

  private var standings: some View {
    VStack(spacing: 16) {
      Image(systemName: last ? "trophy.fill" : "flag.fill").foregroundStyle(Color.fairwayText)
        .font(
          .title)
      Text(last ? winners : "Hole \(game.hole) complete").font(
        .system(.largeTitle, design: .serif)
      ).multilineTextAlignment(.center)
      if last, let record = records.first {
        let rounds = game.players[0].scores
        Text("Your best hole  \(rounds.min() ?? 0)     ·     Highest  \(rounds.max() ?? 0)")
        Text("\(record.pairs) column matches   ·   \(record.squares) squares")
        if records.count > 1
          && records.dropFirst().allSatisfy({ $0.players[0].total > game.players[0].total })
        {
          Text("Personal best").bold().foregroundStyle(Color.fairwayText)
        }
      }
      Button(last ? "Play again" : "Play hole \(game.hole + 1)", action: next).buttonStyle(
        Primary())
      HStack {
        Text("Select a player")
        Spacer()
        Text("Hole     Total")
      }.font(.caption.bold())
      ForEach(
        game.players.indices.sorted { game.players[$0].total < game.players[$1].total },
        id: \.self
      ) { i in
        let p = game.players[i]
        Button {
          index = i
        } label: {
          HStack {
            Text(p.name)
            Spacer()
            Text("\(p.scores.last ?? 0)").frame(width: 48)
            Text("\(p.total)").bold().frame(width: 48)
          }.monospacedDigit().padding(10)
            .background(
              index == i ? Color.surfaceSelected : Color.surface,
              in: RoundedRectangle(cornerRadius: 12))
        }
      }
    }
  }

  private var breakdown: some View {
    let player = game.players[index]
    let result = player.breakdown
    return VStack(spacing: 16) {
      Text("\(player.name)  ·  \(result.score) points").font(.title2)
      Board(
        grid: player.grid, highlighted: Set((result.pairs + result.squares).joined()),
        contrast: contrast, alternate: alternate, compact: true
      )
      .frame(maxWidth: 400)
      LabeledContent("Unmatched cards", value: "\(result.score + result.squares.count * 10)")
      LabeledContent("Column matches (\(result.pairs.count))", value: "0")
      LabeledContent("Square bonus", value: "\(-10 * result.squares.count)")
    }
  }
}

struct Scorecard: View {
  let players: [Player]
  var body: some View {
    ScrollView {
      HStack(alignment: .top, spacing: 0) {
        VStack(spacing: 0) {
          Text("Hole").bold().frame(height: 38)
          ForEach(1...9, id: \.self) { Text("\($0)").frame(height: 38) }
          Text("Total").bold().frame(height: 38)
        }.frame(width: 54)
        if !players.isEmpty {
          column(players[0]).background(Color.surfaceSelected.opacity(0.45))
          ScrollView(.horizontal) {
            HStack(spacing: 0) {
              ForEach(1..<players.count, id: \.self) { column(players[$0]) }
            }
          }
        }
      }.monospacedDigit().background(Color.surface).clipShape(
        RoundedRectangle(cornerRadius: 14))
      VStack(spacing: 12) {
        Text("Standings").font(.title2).frame(maxWidth: .infinity, alignment: .leading)
        ForEach(players.indices.sorted { players[$0].total < players[$1].total }, id: \.self) { i in
          LabeledContent(players[i].name, value: String(players[i].total))
        }
      }.padding()
    }
    .frame(maxWidth: max(440, 54 + CGFloat(players.count) * 84))
    .padding(.horizontal)
    .frame(maxWidth: .infinity)
    .background(Color.canvas)
    .foregroundStyle(Color.ink)
    .navigationTitle("Scorecard")
  }
  private func column(_ player: Player) -> some View {
    VStack(spacing: 0) {
      Text(player.name).bold().lineLimit(1).minimumScaleFactor(0.6).frame(height: 38)
      ForEach(0..<9, id: \.self) { i in
        if i < player.scores.count {
          let score = player.scores[i]
          let best = players.compactMap { i < $0.scores.count ? $0.scores[i] : nil }.min()
          Text("\(score)").frame(width: 64, height: 38)
            .background(score == best ? Color.scorecardBestFill : .clear, in: Capsule())
        } else {
          Text("–").frame(height: 38)
        }
      }
      Text("\(player.total)").bold().frame(height: 38)
    }.frame(width: 84)
  }
}

struct Records: View {
  let records: [Record]
  let stats: Bool
  let back: () -> Void
  var body: some View {
    NavigationStack {
      List {
        if records.isEmpty {
          ContentUnavailableView(
            "No games yet", systemImage: "flag",
            description: Text("Finish nine holes to see your results here.")
          )
          .listRowBackground(Color.clear)
        } else if stats {
          statistics
        } else {
          ForEach(records) { record in
            NavigationLink {
              Scorecard(players: record.players)
                .safeAreaInset(edge: .bottom) {
                  Text(
                    record.players.dropFirst().map { "\($0.name) · \($0.difficulty.rawValue)" }
                      .joined(separator: "   ")
                  ).font(.caption).padding()
                }
            } label: {
              VStack(alignment: .leading) {
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                Text(
                  "\(record.players[0].total) points · \(record.players.count - 1) opponents\(record.won ? " · Won" : "")"
                ).font(.caption)
              }
            }
            .listRowBackground(Color.groupedSurface)
          }
        }
      }.scrollContentBackground(.hidden).background(Color.canvas)
        .navigationTitle(stats ? "Statistics" : "History")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back", action: back) } }
    }
  }
  @ViewBuilder private var statistics: some View {
    let totals = records.map { $0.players[0].total }
    let holes = records.flatMap { $0.players[0].scores }
    let wins = records.filter(\.won).count
    let streaks = records.split(whereSeparator: { !$0.won }).map(\.count)
    Section("Games") {
      LabeledContent("Completed", value: String(records.count))
      LabeledContent("Outright wins", value: String(wins))
      LabeledContent(
        "Win rate",
        value: (Double(wins) / Double(records.count)).formatted(
          .percent.precision(.fractionLength(1))))
      LabeledContent("Current streak", value: String(records.prefix(while: { $0.won }).count))
      LabeledContent("Longest streak", value: String(streaks.max() ?? 0))
    }
    .listRowBackground(Color.groupedSurface)
    Section("Scores") {
      LabeledContent("Best game", value: String(totals.min() ?? 0))
      LabeledContent("Best hole", value: String(holes.min() ?? 0))
      LabeledContent("Average game", value: mean(totals))
      LabeledContent("Average hole", value: mean(holes))
      LabeledContent("Column matches", value: String(records.map(\.pairs).reduce(0, +)))
      LabeledContent("Squares", value: String(records.map(\.squares).reduce(0, +)))
    }
    .listRowBackground(Color.groupedSurface)
  }
  private func mean(_ values: [Int]) -> String {
    (Double(values.reduce(0, +)) / Double(max(values.count, 1))).formatted(
      .number.precision(.fractionLength(1)))
  }
}
