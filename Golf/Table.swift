import SwiftUI

/// The game table. The parent owns the game state; every control submits a
/// single legal `Move` through `play`.
struct Table: View {
  let game: Game
  let play: (Move) -> Void
  let menu: () -> Void
  let scores: () -> Void

  @AppStorage("contrast") private var contrast = false
  @AppStorage("alternate") private var alternate = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var inspecting: Int?
  private var mustFlip: Bool {
    game.legal.contains {
      if case .flip = $0 { return true }
      return false
    }
  }

  private var human: Player { game.players[0] }
  private var isHumanTurn: Bool { game.current == 0 && !game.finished }
  private var hand: [Card?] { human.grid.map { $0.up ? $0.card : nil } }
  private var marked: Set<Int> {
    let result = Scoring.evaluate(hand)
    return Set(result.pairs.flatMap { $0 } + result.squares.flatMap { $0 })
  }

  var body: some View {
    GeometryReader { proxy in
      let narrow = proxy.size.width < 600
      let inset: CGFloat = narrow ? 14 : 28
      VStack(spacing: 0) {
        VStack(spacing: 9) {
          header
          opponentField(width: proxy.size.width - inset * 2)
        }
        .padding(.horizontal, inset)
        .padding(.top, narrow ? 16 : 28)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) {
          Rectangle().fill(Color.ivory.opacity(0.12)).frame(height: 1)
        }

        GeometryReader { playArea in
          ScrollView {
            VStack(spacing: narrow ? 9 : 14) {
              Spacer(minLength: 0)
              if narrow {
                humanBoard(
                  maxWidth: min(
                    proxy.size.width - inset * 2,
                    max(208, (playArea.size.height - 222) * 0.96), 390),
                  compact: true)
                actionPanel
              } else {
                HStack(alignment: .center, spacing: 28) {
                  humanBoard(
                    maxWidth: min(
                      proxy.size.width * 0.44, max(220, (playArea.size.height - 100) * 0.7), 410),
                    compact: false)
                  actionPanel.frame(maxWidth: 300)
                }
                .frame(maxWidth: .infinity)
              }
              Spacer(minLength: 0)
              footer
            }
            .padding(.horizontal, inset)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: playArea.size.height)
          }
          .scrollBounceBehavior(.basedOnSize)
        }
      }
      .background(Color.fairway.ignoresSafeArea())
      .animation(
        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82), value: game.held?.id
      )
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: game.current)
    }
    .sheet(isPresented: Binding(get: { inspecting != nil }, set: { if !$0 { inspecting = nil } })) {
      if let i = inspecting {
        let player = game.players[i]
        VStack(spacing: 18) {
          Text(player.name).font(.title)
          Text("\(player.difficulty.rawValue.capitalized) · \(player.total) points")
          Board(
            grid: player.grid,
            highlighted: Set((player.breakdown.pairs + player.breakdown.squares).joined()),
            contrast: contrast, alternate: alternate, compact: true
          )
          .frame(maxWidth: 320)
          Button("Done") { inspecting = nil }
        }.padding()
      }
    }
    .preferredColorScheme(.light)
  }

  private var header: some View {
    HStack(spacing: 12) {
      Button(action: menu) {
        Image(systemName: "line.3.horizontal").foregroundStyle(Color.ivory)
          .font(.system(size: 17, weight: .semibold))
          .frame(width: 42, height: 42)
          .background(Color.ivory.opacity(0.14), in: Circle())
      }
      .accessibilityLabel("Menu")
      VStack(alignment: .leading, spacing: 2) {
        Text("3×3 GOLF").font(.system(size: 11, weight: .bold, design: .rounded)).tracking(2.4)
          .foregroundStyle(Color.sage)
        Text("Hole \(game.hole) of 9").font(.system(size: 21, weight: .semibold, design: .serif))
          .foregroundStyle(Color.ivory)
      }
      Spacer()
      if game.final {
        Text("FINAL TURN").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1.3)
          .padding(.horizontal, 11).padding(.vertical, 7).background(
            Color.gold.opacity(0.2), in: Capsule()
          ).foregroundStyle(Color.gold)
      }
      Button(action: scores) {
        VStack(spacing: 1) {
          Text("SCORE").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.1)
          Text("\(human.total)").font(.system(size: 18, weight: .semibold, design: .serif))
        }
        .foregroundStyle(Color.ivory)
        .frame(minWidth: 54, minHeight: 42)
        .background(Color.ivory.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
      }
      .accessibilityLabel("Scores. Your total is \(human.total)")
    }
  }

  private func opponentField(width: CGFloat) -> some View {
    let seats = 1..<game.players.count
    let gap: CGFloat = 6
    let seatsPerRow = max(1, Int((width + gap) / (64 + gap)))
    let rows = (seats.count + seatsPerRow - 1) / seatsPerRow
    let columns = max(1, (seats.count + rows - 1) / max(1, rows))
    return VStack(alignment: .leading, spacing: 5) {
      Text("THE FIELD")
        .font(.system(size: 10, weight: .bold, design: .rounded))
        .tracking(1.5)
        .foregroundStyle(Color.sage)
        .accessibilityAddTraits(.isHeader)

      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: columns),
        spacing: gap
      ) {
        ForEach(seats, id: \.self) { index in
          opponentTile(game.players[index], index: index)
        }
      }
    }
    .frame(maxWidth: CGFloat(columns) * 116 + CGFloat(columns - 1) * gap)
    .frame(maxWidth: .infinity)
  }

  private func opponentTile(_ player: Player, index: Int) -> some View {
    let active = !game.finished && game.current == index
    let outline = RoundedRectangle(cornerRadius: 9)
    return Button {
      inspecting = index
    } label: {
      VStack(spacing: 3) {
        HStack(spacing: 3) {
          Text(player.name)
            .fontWeight(active ? .heavy : .semibold)
            .lineLimit(1)
          Spacer(minLength: 0)
          Text(String(player.total)).monospacedDigit().fixedSize()
        }
        .font(.system(size: 11, design: .rounded))
        .foregroundStyle(active ? Color.gold : Color.ivory)
        .padding(.horizontal, 5)

        Grid(horizontalSpacing: 2, verticalSpacing: 2) {
          ForEach(0..<3, id: \.self) { row in
            GridRow {
              ForEach(0..<3, id: \.self) { column in
                let slot = player.grid[row * 3 + column]
                Text(slot.up ? slot.card.label : "·")
                  .font(.system(size: active ? 12 : 9, weight: .bold, design: .serif))
                  .foregroundStyle(slot.up ? Color.pine : Color.sage)
                  .frame(width: active ? 19 : 15, height: active ? 15 : 11)
                  .background(
                    slot.up ? Color.ivory : Color.pine, in: RoundedRectangle(cornerRadius: 3)
                  )
                  .contentTransition(.numericText())
              }
            }
          }
        }
        .frame(height: 49)
      }
      .padding(.vertical, 4)
      .frame(maxWidth: .infinity)
      .background(active ? Color.pine : Color.ivory.opacity(0.13), in: outline)
      .overlay {
        outline.strokeBorder(
          active ? Color.gold : Color.ivory.opacity(0.18),
          lineWidth: active ? 2 : 1)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(player.name), \(player.total) points")
    .accessibilityValue(active ? "Taking a turn" : "")
    .accessibilityHint("Opens this opponent’s grid")
  }

  private func humanBoard(maxWidth: CGFloat, compact: Bool) -> some View {
    VStack(spacing: 9) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(human.name.uppercased()).font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.4).foregroundStyle(Color.sage)
          Text(
            isHumanTurn
              ? (mustFlip
                ? "Flip a hidden card" : (game.held == nil ? "Draw a card" : "Choose a card"))
              : (game.finished ? "Hole complete" : "Waiting on the field")
          )
          .font(.system(size: 16, weight: .medium, design: .serif)).foregroundStyle(Color.ivory)
        }
        Spacer()
        if !human.breakdown.squares.isEmpty {
          Text("−10  SQUARE").font(.caption.bold()).foregroundStyle(Color.gold)
        } else if game.final {
          Text("LAST CHANCE").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1)
            .foregroundStyle(Color.gold)
        }
      }
      Board(
        grid: human.grid, highlighted: marked, contrast: contrast, alternate: alternate,
        compact: compact, dragID: isHumanTurn ? game.held?.id : nil
      ) { index in
        guard isHumanTurn else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.78)) {
          handleCardTap(index)
        }
      }
      .frame(maxWidth: maxWidth)
      .frame(maxWidth: .infinity)
    }
  }

  private func handleCardTap(_ index: Int) {
    if game.held != nil {
      if game.legal.contains(.replace(index)) { play(.replace(index)) }
    } else if game.legal.contains(.flip(index)) {
      play(.flip(index))
    } else if game.legal.contains(.reject) {
      play(.reject)
    }
  }

  private var actionPanel: some View {
    VStack(spacing: 8) {
      if isHumanTurn, let held = game.held {
        HStack(spacing: 9) {
          Text("IN HAND").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.2)
            .foregroundStyle(Color.sage)
          PlayingCard(
            card: held, faceUp: true, compact: true, alternate: alternate, contrast: contrast
          )
          .frame(width: 43, height: 59)
          .draggable("golf-\(held.id)")
          Text("\(held.label)\(held.suit) · Tap or drag to replace").accessibilityIdentifier(
            "heldCard"
          ).font(.system(size: 11, design: .rounded)).foregroundStyle(Color.ivory.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.ivory.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        if isHumanTurn && game.legal.contains(.reject) {
          Button {
            play(.reject)
          } label: {
            Label(
              game.final
                ? "Discard and reveal all"
                : (hand.compactMap { $0 }.count == 8
                  ? "Discard, then flip or pass" : "Discard and flip"),
              systemImage: "arrow.uturn.backward"
            )
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.ivory)
            .frame(maxWidth: .infinity).padding(.vertical, 9)
            .background(Color.gold.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
          }
          .buttonStyle(.plain)
          .accessibilityHint(
            game.final
              ? "Reveal all remaining cards."
              : "Discard the stock card before choosing your next action.")
        }
      } else if isHumanTurn && mustFlip {
        Text("Select any face-down card to reveal it.").font(.subheadline).foregroundStyle(
          Color.ivory)
      } else {
        HStack(spacing: 8) {
          pileButton(
            title: "STOCK", symbol: "square.stack.3d.up.fill", move: .stock,
            enabled: isHumanTurn && game.legal.contains(.stock), hidden: true)
          pileButton(
            title: "DISCARD", symbol: "arrow.uturn.down", move: .discardPile,
            enabled: isHumanTurn && game.legal.contains(.discardPile), hidden: false)
        }
      }
      if isHumanTurn && game.legal.contains(.pass) {
        Button {
          play(.pass)
        } label: {
          Text("Pass this turn").font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.ivory.opacity(0.72)).frame(maxWidth: .infinity).padding(
              .vertical, 8)
        }.buttonStyle(.plain)
      }
      if game.finished {
        HStack(spacing: 6) {
          Image(systemName: "flag.fill")
          Text("Hole complete · tap Scores for the card")
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(Color.gold)
        .frame(maxWidth: .infinity).padding(.vertical, 8)
      }
    }
  }

  private func pileButton(title: String, symbol: String, move: Move, enabled: Bool, hidden: Bool)
    -> some View
  {
    Button {
      if enabled { play(move) }
    } label: {
      VStack(spacing: 5) {
        if hidden {
          PlayingCard(
            card: nil, faceUp: false, compact: true, alternate: alternate, contrast: contrast
          ).frame(width: 43, height: 59)
        } else if let top = game.discard.last {
          PlayingCard(
            card: top, faceUp: true, compact: true, alternate: alternate, contrast: contrast
          ).frame(width: 43, height: 59)
        } else {
          Image(systemName: symbol).font(.system(size: 20, weight: .medium)).frame(
            width: 43, height: 59
          ).background(Color.ivory.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
        }
        Text(title).font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1)
        Text(hidden ? "Draw" : (game.discard.last.map { "\($0.points) points" } ?? "Empty")).font(
          .system(size: 9, design: .rounded)
        ).opacity(0.68)
      }
      .foregroundStyle(enabled ? Color.ivory : Color.ivory.opacity(0.4))
      .frame(maxWidth: .infinity).padding(.vertical, 9)
      .background(
        enabled ? Color.ivory.opacity(0.1) : Color.ivory.opacity(0.045),
        in: RoundedRectangle(cornerRadius: 12)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 12).stroke(
          enabled ? Color.gold.opacity(0.42) : Color.ivory.opacity(0.08), lineWidth: 1))
    }
    .buttonStyle(.plain).disabled(!enabled)
    .accessibilityLabel(
      hidden
        ? "Draw from stock"
        : "Take discard, " + (game.discard.last.map { $0.label + $0.suit } ?? "empty")
    )
    .accessibilityHint(
      hidden ? "The stock card is hidden until drawn." : "Draw the visible discard card.")
  }

  private var footer: some View {
    HStack(spacing: 7) {
      Circle().fill(game.finished ? Color.gold : (game.current == 0 ? Color.gold : Color.sage))
        .frame(width: 6, height: 6)
      Text(
        game.finished
          ? "HOLE \(game.hole) COMPLETE"
          : (game.current == 0
            ? "YOUR TURN" : "\(game.players[game.current].name.uppercased()) IS PLAYING")
      )
      .font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.25)
      Spacer()
      Text("LOW SCORE WINS").font(.system(size: 8, weight: .medium, design: .rounded)).tracking(0.8)
        .foregroundStyle(Color.ivory.opacity(0.5))
    }
    .foregroundStyle(Color.sage)
    .padding(.top, 7)
    .overlay(alignment: .top) { Rectangle().fill(Color.ivory.opacity(0.12)).frame(height: 1) }
  }
}

/// Reusable nine card board used by the table and score summaries.
struct Board: View {
  let grid: [Slot]
  var highlighted: Set<Int> = []
  var contrast: Bool = false
  var alternate: Bool = false
  var compact: Bool = false
  var dragID: Int? = nil
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var onTap: ((Int) -> Void)? = nil

  @State private var dealt = false
  private let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: 3)

  var body: some View {
    LazyVGrid(columns: columns, spacing: 7) {
      ForEach(Array(grid.prefix(9).enumerated()), id: \.offset) { item in
        let index = item.offset
        let slot = item.element
        Button {
          onTap?(index)
        } label: {
          PlayingCard(
            card: slot.card, faceUp: slot.up, compact: compact, alternate: alternate,
            contrast: contrast
          )
          .aspectRatio(compact ? 0.96 : 0.70, contentMode: .fit)
          .overlay {
            RoundedRectangle(cornerRadius: 10)
              .stroke(
                highlighted.contains(index) ? Color.gold : Color.clear,
                lineWidth: highlighted.contains(index) ? 3 : 2)
          }
          .shadow(
            color: highlighted.contains(index) ? Color.gold.opacity(0.2) : .black.opacity(0.12),
            radius: 4, y: 2)
        }
        .buttonStyle(CardPressStyle())
        .dropDestination(for: String.self) { values, _ in
          guard let dragID, values.first == "golf-\(dragID)" else { return false }
          onTap?(index)
          return true
        }
        .id(slot.up ? slot.card.id : -index - 1)
        .transition(
          reduceMotion
            ? .identity
            : .asymmetric(
              insertion: .modifier(active: Tilt(angle: 90), identity: Tilt(angle: 0)),
              removal: .modifier(active: Tilt(angle: -90), identity: Tilt(angle: 0)))
        )
        .offset(y: dealt || reduceMotion || onTap == nil ? 0 : -50)
        .opacity(dealt || reduceMotion || onTap == nil ? 1 : 0)
        .animation(
          reduceMotion ? nil : .easeOut(duration: 0.22).delay(Double(index) * 0.045), value: dealt
        )
        .disabled(onTap == nil)
        .accessibilityLabel(
          cardDescription(slot, index: index, matched: highlighted.contains(index))
        )
        .accessibilityHint(onTap == nil ? "" : "Tap to play this card.")
      }
    }
    .onAppear { dealt = true }
    .padding(10)
    .background(Color.pine.opacity(0.48), in: RoundedRectangle(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.gold.opacity(0.25), lineWidth: 1))
  }

  private func cardDescription(_ slot: Slot, index: Int, matched: Bool) -> String {
    let position = [
      "top left", "top middle", "top right", "middle left", "center", "middle right", "bottom left",
      "bottom middle", "bottom right",
    ][min(index, 8)]
    guard slot.up else { return "Face down card, \(position)" }
    return
      "\(slot.card.label) of \(slot.card.suit), \(position), \(slot.card.points) points\(matched ? ", matched pair or square" : "")"
  }
}

private struct PlayingCard: View {
  let card: Card?
  let faceUp: Bool
  let compact: Bool
  let alternate: Bool
  let contrast: Bool

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: compact ? 7 : 10)
        .fill(faceUp ? Color.ivory : Color.pine)
      if faceUp, let card {
        GeometryReader { geo in
          let side = min(geo.size.width, geo.size.height)
          ZStack {
            Text(card.label).font(.system(size: side * 0.29, weight: .bold, design: .serif))
              .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Text(card.suit).font(.system(size: side * 0.43)).offset(y: side * 0.07)
            Text(String(card.points)).font(.system(size: side * 0.15, weight: .semibold))
              .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
          }.padding(side * 0.08).foregroundStyle(cardColor(card.suit))
        }
      } else {
        RoundedRectangle(cornerRadius: compact ? 4 : 7)
          .stroke(Color.gold.opacity(contrast ? 0.9 : 0.62), lineWidth: 1)
          .padding(4)
        ZStack {
          ForEach(0..<3, id: \.self) { row in
            HStack(spacing: compact ? 3 : 5) {
              ForEach(0..<3, id: \.self) { col in
                Circle().fill(Color.sage.opacity(contrast ? 0.95 : 0.72)).frame(
                  width: compact ? 3 : 4, height: compact ? 3 : 4
                ).overlay(Circle().stroke(Color.gold.opacity(0.5), lineWidth: 0.4))
              }
            }
            .offset(y: CGFloat(row - 1) * (compact ? 8 : 12))
          }
          Text(alternate ? "✦" : "G").font(
            .system(size: compact ? 11 : 14, weight: .bold, design: .serif)
          ).foregroundStyle(Color.gold).padding(3).background(Color.pine, in: Circle())
        }
      }
    }
    .overlay(
      RoundedRectangle(cornerRadius: compact ? 7 : 10).stroke(
        faceUp ? Color.sand.opacity(0.8) : Color.gold.opacity(0.68), lineWidth: 1)
    )

    .accessibilityHidden(true)
  }

  private func cardColor(_ suit: String) -> Color {
    let red =
      suit == "♥" || suit == "♦" || suit.lowercased().contains("heart")
      || suit.lowercased().contains("diamond")
    if contrast { return red ? Color(rgb: 0x970021) : .black }
    return red ? Color.berry : Color.pine
  }
}

private struct CardPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
  }
}

extension Card {
  fileprivate var label: String {
    switch rank {
    case 1: return "A"
    case 11: return "J"
    case 12: return "Q"
    case 13: return "K"
    default: return String(rank)
    }
  }
}

private struct Tilt: ViewModifier {
  let angle: Double
  func body(content: Content) -> some View {
    content.rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0))
      .opacity(angle == 0 ? 1 : 0)
  }
}

#if DEBUG
  private struct TablePreview: View {
    @State private var game: Game

    init(activeOpponent: Int = 0) {
      var preview = Game(
        names: ["You", "Hazel", "Ari", "Mina", "Theo", "Sam", "Felix", "Rose", "Lily"],
        difficulties: Array(repeating: .medium, count: 9))
      preview.current = activeOpponent
      for index in preview.players.indices.dropFirst() {
        for slot in 0..<index {
          preview.players[index].grid[slot].up = true
        }
      }
      _game = State(initialValue: preview)
    }

    var body: some View {
      Table(game: game, play: { game.play($0) }, menu: {}, scores: {})
    }
  }

  #Preview("Compact", traits: .fixedLayout(width: 375, height: 700)) { TablePreview() }
  #Preview("Compact · AI turn", traits: .fixedLayout(width: 320, height: 600)) {
    TablePreview(activeOpponent: 8)
  }
  #Preview("Expanded", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(activeOpponent: 3)
  }
#endif
