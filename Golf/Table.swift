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
  @ScaledMetric(relativeTo: .footnote) private var opponentScale: CGFloat = 1
  @State private var inspecting: Int?
  @State private var headerHeight: CGFloat = 50
  @State private var fieldHeight: CGFloat = 105
  @State private var controlsHeight: CGFloat = 74
  private let previewDivision: CGRect?

  init(
    game: Game, play: @escaping (Move) -> Void, menu: @escaping () -> Void,
    scores: @escaping () -> Void, previewDivision: CGRect? = nil
  ) {
    self.game = game
    self.play = play
    self.menu = menu
    self.scores = scores
    self.previewDivision = previewDivision
  }

  private var mustFlip: Bool {
    game.legal.contains {
      if case .flip = $0 { return true }
      return false
    }
  }

  private var canPass: Bool { isHumanTurn && game.legal.contains(.pass) }

  private var human: Player { game.players[0] }
  private var isHumanTurn: Bool { game.current == 0 && !game.finished }
  private var hand: [Card?] { human.grid.map { $0.up ? $0.card : nil } }
  private var marked: Set<Int> {
    let result = Scoring.evaluate(hand)
    return Set(result.pairs.flatMap { $0 } + result.squares.flatMap { $0 })
  }

  var body: some View {
    GeometryReader { proxy in
      let division = previewDivision ?? activeDivision(in: proxy)
      table(size: proxy.size, division: division)
        .background(Color.tableFelt.ignoresSafeArea())
        .animation(
          reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82), value: game.held?.id
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: game.current)
    }
    .sheet(isPresented: Binding(get: { inspecting != nil }, set: { if !$0 { inspecting = nil } })) {
      if let i = inspecting {
        let player = game.players[i]
        ScrollView {
          VStack(spacing: 18) {
            Text(player.name).font(.title)
            Text("\(player.difficulty.rawValue.capitalized) · \(player.total) points")
            Board(
              grid: player.grid,
              highlighted: Set((player.breakdown.pairs + player.breakdown.squares).joined()),
              contrast: contrast, alternate: alternate, compact: true
            )
            .frame(maxWidth: 380)
          }
          .padding()
          .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .safeAreaInset(edge: .bottom) {
          Button("Done") { inspecting = nil }
            .frame(minHeight: 44)
        }
        .foregroundStyle(Color.ink)
        .tint(Color.accent)
        .presentationBackground(Color.canvas)
      }
    }
  }

  private func activeDivision(in proxy: GeometryProxy) -> CGRect? {
    if #available(iOS 27.1, *) {
      return proxy.reservedRegions(kind: .division, layoutDirectionBehavior: .fixed)
        .map(\.frame)
        .first { division in
          // A division along an outer edge has no usable pane on its other side.
          if division.height > division.width {
            return division.minX > 0 && division.maxX < proxy.size.width
          }
          return division.minY > 0 && division.maxY < proxy.size.height
        }
    }
    return nil
  }

  private func table(size: CGSize, division: CGRect?) -> some View {
    let layout = TablePaneLayout(
      size: size, division: division, headerHeight: headerHeight, fieldHeight: fieldHeight,
      controlsHeight: controlsHeight)
    let boardWidth = layout.boardWidth
    let tileScale =
      layout.largeControls && layout.field.width >= 440
      ? opponentScale * 1.18 : opponentScale
    let controlsAlignment: Alignment = division == nil ? .center : .bottomTrailing

    // Always mount the same four panes. Frame and position changes move the
    // live views, preserving the board's local state and the held-card view.
    return ZStack(alignment: .topLeading) {
      pane(in: layout.header, alignment: .topLeading) {
        header.onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { headerHeight = $0 }
      }
      pane(in: layout.field, alignment: layout.compactLandscape ? .center : .top) {
        if layout.compactLandscape {
          opponentRow(width: layout.field.width)
        } else {
          opponentField(width: layout.field.width, narrow: !layout.expanded, scale: tileScale)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { fieldHeight = $0 }
        }
      }
      pane(in: layout.board, alignment: division == nil ? .center : .top) {
        humanBoard(maxWidth: boardWidth, cardAspectRatio: layout.cardAspectRatio)
          .frame(width: boardWidth)
      }
      pane(in: layout.controls, alignment: controlsAlignment) {
        actionPanel(large: layout.largeControls)
          .frame(maxWidth: layout.expanded ? 500 : 360)
          .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { controlsHeight = $0 }
      }
    }
    .frame(width: size.width, height: size.height)
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: layout)
  }

  private func pane<Content: View>(
    in frame: CGRect, alignment: Alignment, @ViewBuilder content: () -> Content
  ) -> some View {
    ScrollView {
      content()
        .frame(maxWidth: .infinity, minHeight: frame.height, alignment: alignment)
    }
    .scrollBounceBehavior(.basedOnSize)
    .frame(width: frame.width, height: frame.height)
    .position(x: frame.midX, y: frame.midY)
  }

  private var header: some View {
    HStack(spacing: 10) {
      Button(action: menu) {
        Image(systemName: "line.3.horizontal")
          .font(.title3.weight(.semibold))
          .foregroundStyle(Color.tableText)
          .frame(minWidth: 50, minHeight: 50)
          .background(Color.tableText.opacity(0.14), in: Circle())
      }
      .accessibilityLabel("Menu")

      if game.final && !game.finished {
        finalTurnBanner
      } else {
        VStack(alignment: .leading, spacing: 2) {
          Text("3×3 GOLF")
            .font(.system(.footnote, design: .rounded).bold())
            .tracking(1.2)
            .foregroundStyle(Color.tableMuted)
          Text("Hole \(game.hole) of 9")
            .font(.system(.title, design: .serif).weight(.semibold))
            .foregroundStyle(Color.tableText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      Button(action: scores) {
        VStack(spacing: 0) {
          Text("SCORE").font(.footnote.bold())
          Text("\(human.total)").font(.system(.title2, design: .serif).bold())
            .monospacedDigit()
        }
        .foregroundStyle(Color.tableText)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(minWidth: 60, minHeight: 50)
        .background(Color.tableText.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
      }
      .accessibilityLabel("Scores. Your total is \(human.total)")
    }
  }

  private var finalTurnBanner: some View {
    let player = game.players[game.current].name
    let title =
      if game.isAwaitingFinalDraw {
        isHumanTurn ? "Your last draw" : "\(player)’s last draw"
      } else {
        isHumanTurn ? "Play your final card" : "\(player)’s final turn"
      }

    return VStack(alignment: .leading, spacing: 2) {
      Label("Hole \(game.hole) of 9", systemImage: "flag.checkered")
        .font(.footnote.weight(.semibold))
      Text(title)
        .font(.system(.title3, design: .serif).bold())
        .fixedSize(horizontal: false, vertical: true)
    }
    .foregroundStyle(Color.onTableGold)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 9)
    .padding(.vertical, 6)
    .background(Color.tableGold, in: RoundedRectangle(cornerRadius: 12))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  private func opponentRow(width: CGFloat) -> some View {
    let count = CGFloat(game.players.count - 1)
    let tileWidth = max(92 * opponentScale, (width + 6) / count - 6)
    return ScrollViewReader { reader in
      ScrollView(.horizontal) {
        HStack(spacing: 6) {
          ForEach(1..<game.players.count, id: \.self) { index in
            opponentTile(game.players[index], index: index, scale: opponentScale)
              .frame(width: tileWidth)
              .id(index)
          }
        }
      }
      .scrollBounceBehavior(.basedOnSize)
      .onChange(of: game.current, initial: true) { _, seat in
        if seat > 0 { reader.scrollTo(seat, anchor: .center) }
      }
    }
  }

  private func opponentField(width: CGFloat, narrow: Bool, scale: CGFloat) -> some View {
    let seats = 1..<game.players.count
    let gap: CGFloat = 6
    let minimumTileWidth = (narrow ? 67 : 88) * scale
    let seatsPerRow = max(1, Int((width + gap) / (minimumTileWidth + gap)))
    let rows = (seats.count + seatsPerRow - 1) / seatsPerRow
    let columns = max(1, (seats.count + rows - 1) / max(1, rows))
    return VStack(alignment: .leading, spacing: 5) {
      Text("THE FIELD")
        .font(.system(.footnote, design: .rounded).bold())
        .tracking(1)
        .foregroundStyle(Color.tableMuted)
        .accessibilityAddTraits(.isHeader)

      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: columns),
        spacing: gap
      ) {
        ForEach(seats, id: \.self) { index in
          opponentTile(game.players[index], index: index, scale: scale)
        }
      }
    }
    .frame(maxWidth: CGFloat(columns) * 144 * scale + CGFloat(columns - 1) * gap)
    .frame(maxWidth: .infinity)
  }

  private func opponentTile(_ player: Player, index: Int, scale: CGFloat) -> some View {
    let active = !game.finished && game.current == index
    let lastDraw = active && game.isAwaitingFinalDraw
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
        .font(.system(size: 14 * scale, design: .rounded))
        .foregroundStyle(
          lastDraw ? Color.onTableGold : (active ? Color.tableGold : Color.tableText)
        )
        .padding(.horizontal, 5)

        Grid(horizontalSpacing: 1.5 * scale, verticalSpacing: 2 * scale) {
          ForEach(0..<3, id: \.self) { row in
            GridRow {
              ForEach(0..<3, id: \.self) { column in
                let slot = player.grid[row * 3 + column]
                Text(slot.up ? slot.card.label : "·")
                  .font(
                    .system(size: (active ? 15 : 12) * scale, weight: .bold, design: .serif)
                  )
                  .foregroundStyle(slot.up ? Color.cardBlack : Color.tableMuted)
                  .frame(
                    width: (active ? 21 : 18) * scale,
                    height: (active ? 18 : 15) * scale
                  )
                  .background(
                    slot.up ? Color.cardFace : Color.cardBack, in: RoundedRectangle(cornerRadius: 3)
                  )
                  .contentTransition(.numericText())
              }
            }
          }
        }
        .frame(height: 58 * scale)
      }
      .padding(.vertical, 4)
      .frame(maxWidth: .infinity)
      .background(
        lastDraw
          ? Color.tableGold : (active ? Color.tableActiveTile : Color.tableText.opacity(0.13)),
        in: outline
      )
      .overlay {
        outline.strokeBorder(
          active ? Color.tableGold : Color.tableText.opacity(0.18),
          lineWidth: active ? 2 : 1)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(player.name), \(player.total) points")
    .accessibilityValue(lastDraw ? "Last draw" : (active ? "Taking a turn" : ""))
    .accessibilityHint("Opens this opponent’s grid")
  }

  private func humanBoard(maxWidth: CGFloat, cardAspectRatio: CGFloat) -> some View {
    VStack(spacing: 9) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(human.name).font(.system(.subheadline, design: .rounded).bold()).foregroundStyle(
            Color.tableMuted)
          Text(
            isHumanTurn
              ? (canPass
                ? "Flip or pass"
                : (mustFlip
                  ? "Flip a hidden card" : (game.held == nil ? "Draw a card" : "Choose a card")))
              : (game.finished ? "Hole complete" : "\(game.players[game.current].name) is playing")
          )
          .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(Color.tableText)
        }
        Spacer()
        if !human.breakdown.squares.isEmpty {
          Text("−10 Square").font(.subheadline.bold()).foregroundStyle(Color.tableGold)
        }
      }
      Board(
        grid: human.grid, highlighted: marked, contrast: contrast, alternate: alternate,
        cardAspectRatio: cardAspectRatio, dragID: isHumanTurn ? game.held?.id : nil,
        interactive: isHumanTurn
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
    }
  }

  private func actionPanel(large: Bool) -> some View {
    VStack(spacing: 8) {
      if isHumanTurn, let held = game.held {
        HStack(spacing: 9) {
          PlayingCard(
            card: held, faceUp: true, compact: true, alternate: alternate, contrast: contrast
          )
          .frame(width: large ? 76 : 56, height: large ? 96 : 70)
          .draggable("golf-\(held.id)")
          VStack(alignment: .leading, spacing: 4) {
            Text("\(held.label)\(held.suit) in hand")
              .font(.headline)
              .accessibilityIdentifier("heldCard")
            Text("Tap or drag to replace").font(.subheadline)
          }
          .foregroundStyle(Color.tableText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.tableText.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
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
            .font(.headline)
            .foregroundStyle(Color.tableText)
            .frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 8)
            .background(Color.tableGold.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
          }
          .buttonStyle(.plain)
          .accessibilityHint(
            game.final
              ? "Reveal all remaining cards."
              : "Discard the stock card before choosing your next action.")
        }
      } else if isHumanTurn && mustFlip {
        Text(
          canPass
            ? "Flip your last card to start the final turn, or pass."
            : "Select any face-down card to reveal it."
        )
        .font(.body)
        .foregroundStyle(Color.tableText)
        .multilineTextAlignment(.center)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: large ? 14 : 8) { drawPiles(large: large) }
          VStack(spacing: 8) { drawPiles(large: large) }
        }
      }
      if canPass {
        passButton
      }
      if game.finished {
        HStack(spacing: 6) {
          Image(systemName: "flag.fill")
          Text("Hole complete · revealing results…")
        }
        .font(.headline).foregroundStyle(Color.tableGold)
        .frame(maxWidth: .infinity).padding(.vertical, 8)
      }
    }
  }

  private var passButton: some View {
    Button {
      play(.pass)
    } label: {
      Label("Pass this turn", systemImage: "forward.end.fill")
        .font(.headline)
        .foregroundStyle(Color.tableText)
        .frame(maxWidth: .infinity, minHeight: 48)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color.tableBerry, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
          RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Color.tableText.opacity(contrast ? 1 : 0.72), lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 12))
    }
    .buttonStyle(CardPressStyle())
    .accessibilityHint("Keep your last card face down and end your turn.")
  }

  @ViewBuilder private func drawPiles(large: Bool) -> some View {
    pileButton(
      title: "Stock", symbol: "square.stack.3d.up.fill", move: .stock,
      enabled: isHumanTurn && game.legal.contains(.stock), hidden: true, large: large)
    pileButton(
      title: "Discard", symbol: "arrow.uturn.down", move: .discardPile,
      enabled: isHumanTurn && game.legal.contains(.discardPile), hidden: false, large: large)
  }

  private func pileButton(
    title: String, symbol: String, move: Move, enabled: Bool, hidden: Bool, large: Bool
  )
    -> some View
  {
    let lastDraw = enabled && game.isAwaitingFinalDraw
    return Button {
      if enabled { play(move) }
    } label: {
      ViewThatFits(in: .horizontal) {
        if !large {
          HStack(spacing: 8) {
            pileArtwork(symbol: symbol, hidden: hidden).frame(width: 46, height: 58)
            pileText(title: title, hidden: hidden)
              .fixedSize(horizontal: true, vertical: false)
          }
        }
        VStack(spacing: 6) {
          pileArtwork(symbol: symbol, hidden: hidden)
            .frame(width: large ? 76 : 46, height: large ? 96 : 58)
          pileText(title: title, hidden: hidden, alignment: .center)
            .multilineTextAlignment(.center)
        }
      }
      .foregroundStyle(
        lastDraw ? Color.onTableGold : (enabled ? Color.tableText : Color.tableText.opacity(0.72))
      )
      .padding(8)
      .frame(maxWidth: .infinity)
      .background(
        lastDraw
          ? Color.tableGold
          : (enabled ? Color.tableText.opacity(0.1) : Color.tableText.opacity(0.045)),
        in: RoundedRectangle(cornerRadius: 12)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 12).stroke(
          enabled ? Color.tableGold.opacity(0.42) : Color.tableText.opacity(0.08), lineWidth: 1))
    }
    .buttonStyle(.plain).disabled(!enabled)
    .accessibilityLabel(
      hidden
        ? "Draw from stock"
        : "Take discard, " + (game.discard.last.map { $0.label + $0.suit } ?? "empty")
    )
    .accessibilityHint(
      lastDraw
        ? "This is your last draw of the hole."
        : (hidden ? "The stock card is hidden until drawn." : "Draw the visible discard card."))
  }

  @ViewBuilder
  private func pileArtwork(symbol: String, hidden: Bool) -> some View {
    if hidden || game.discard.last != nil {
      PlayingCard(
        card: hidden ? nil : game.discard.last, faceUp: !hidden, compact: true,
        alternate: alternate, contrast: contrast
      )
    } else {
      Image(systemName: symbol)
        .font(.title3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.tableText.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
    }
  }

  private func pileText(
    title: String, hidden: Bool, alignment: HorizontalAlignment = .leading
  ) -> some View {
    VStack(alignment: alignment, spacing: 2) {
      Text(title).font(.headline)
      Text(hidden ? "Draw" : (game.discard.last.map { "\($0.points) pts" } ?? "Empty"))
        .font(.subheadline)
    }
  }

}

/// Reusable nine card board used by the table and score summaries.
struct Board: View {
  let grid: [Slot]
  var highlighted: Set<Int> = []
  var contrast: Bool = false
  var alternate: Bool = false
  var compact: Bool = false
  var cardAspectRatio: CGFloat? = nil
  var dragID: Int? = nil
  var interactive: Bool = true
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
          .aspectRatio(cardAspectRatio ?? (compact ? 0.96 : 0.70), contentMode: .fit)
          .overlay {
            RoundedRectangle(cornerRadius: 10)
              .stroke(
                highlighted.contains(index) ? Color.tableGold : Color.clear,
                lineWidth: highlighted.contains(index) ? 3 : 2)
          }
          .shadow(
            color: highlighted.contains(index)
              ? Color.tableGold.opacity(0.2) : .black.opacity(0.12),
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
        .disabled(onTap == nil || !interactive)
        .accessibilityLabel(
          cardDescription(slot, index: index, matched: highlighted.contains(index))
        )
        .accessibilityHint(onTap == nil || !interactive ? "" : "Tap to play this card.")
      }
    }
    .onAppear { dealt = true }
    .padding(10)
    .background(Color.boardWell, in: RoundedRectangle(cornerRadius: 16))
    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.tableGold.opacity(0.25), lineWidth: 1))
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
    let outline = RoundedRectangle(cornerRadius: compact ? 7 : 10)
    GeometryReader { geometry in
      let side = min(geometry.size.width, geometry.size.height)
      if faceUp, let card {
        HStack(spacing: 0) {
          VStack(alignment: .leading, spacing: 0) {
            Text(card.label)
              .font(.system(size: side * 0.40, weight: .heavy, design: .serif))
              .minimumScaleFactor(0.75)
              .lineLimit(1)
            Spacer(minLength: 0)
            Text(String(card.points))
              .font(.system(size: side * 0.23, weight: .bold, design: .rounded))
              .monospacedDigit()
          }
          .frame(width: side * 0.42, alignment: .leading)

          Text(card.suit)
            .font(.system(size: side * 0.66, weight: .semibold))
            .minimumScaleFactor(0.65)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(side * 0.07)
        .foregroundStyle(cardColor(card.suit))
      } else {
        ZStack {
          RoundedRectangle(cornerRadius: compact ? 4 : 7)
            .stroke(Color.tableGold.opacity(contrast ? 0.9 : 0.62), lineWidth: 1)
            .padding(side * 0.07)

          Grid(horizontalSpacing: side * 0.13, verticalSpacing: side * 0.13) {
            ForEach(0..<3, id: \.self) { row in
              GridRow {
                ForEach(0..<3, id: \.self) { column in
                  Circle().fill(Color.tableMuted.opacity(contrast ? 0.95 : 0.8))
                    .frame(width: side * 0.055, height: side * 0.055)
                    .opacity(row == 1 && column == 1 ? 0 : 1)
                }
              }
            }
          }
          Text(alternate ? "✦" : "G")
            .font(.system(size: side * 0.29, weight: .bold, design: .serif))
            .foregroundStyle(Color.tableGold)
            .padding(side * 0.025)
            .background(Color.cardBack, in: Circle())
        }
      }
    }
    .background(faceUp ? Color.cardFace : Color.cardBack, in: outline)
    .overlay {
      outline.strokeBorder(
        faceUp ? Color.cardBorder : Color.tableGold.opacity(0.68), lineWidth: 1)
    }
    .accessibilityHidden(true)
  }

  private func cardColor(_ suit: String) -> Color {
    let red = suit == "♥" || suit == "♦"
    if contrast { return red ? Color.cardRedContrast : .black }
    return red ? Color.cardRed : Color.cardBlack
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
    @State private var pose: PreviewPose
    private let showsPosePicker: Bool

    private enum PreviewPose: String, CaseIterable {
      case flat = "Flat"
      case book = "Book"
      case tabletop = "Tabletop"

      func division(in size: CGSize) -> CGRect? {
        switch self {
        case .flat: nil
        case .book: CGRect(x: size.width / 2 - 12, y: 0, width: 24, height: size.height)
        case .tabletop: CGRect(x: 0, y: size.height / 2 - 12, width: size.width, height: 24)
        }
      }
    }

    init(
      activeOpponent: Int = 0, finalDraw: Bool = false, canPass: Bool = false,
      showsPosePicker: Bool = false
    ) {
      self.showsPosePicker = showsPosePicker
      _pose = State(initialValue: .flat)
      var preview = Game(
        names: ["You", "Hazel", "Ari", "Mina", "Theo", "Sam", "Felix", "Rose", "Lily"],
        difficulties: Array(repeating: .medium, count: 9))
      preview.current = activeOpponent
      for slot in [0, 4, 7] {
        preview.players[0].grid[slot].up = true
      }
      for index in preview.players.indices.dropFirst() {
        for slot in 0..<index {
          preview.players[index].grid[slot].up = true
        }
      }
      if finalDraw {
        let previous = (activeOpponent + preview.players.count - 1) % preview.players.count
        preview.current = previous
        for slot in 0..<8 {
          preview.players[previous].grid[slot].up = true
        }
        preview.play(.stock)
        preview.play(.replace(8))
      } else if canPass {
        preview.current = 0
        for slot in 0..<8 {
          preview.players[0].grid[slot].up = true
        }
        preview.play(.stock)
        preview.play(.reject)
      }
      _game = State(initialValue: preview)
    }

    var body: some View {
      VStack(spacing: 0) {
        if showsPosePicker {
          Picker("Fold pose", selection: $pose) {
            ForEach(PreviewPose.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }
          .pickerStyle(.segmented)
          .padding()
        }
        GeometryReader { proxy in
          Table(
            game: game, play: { game.play($0) }, menu: {}, scores: {},
            previewDivision: pose.division(in: proxy.size))
        }
      }
    }
  }

  #Preview("Compact", traits: .fixedLayout(width: 375, height: 700)) { TablePreview() }
  #Preview("Compact · Dark", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview().preferredColorScheme(.dark)
  }
  #Preview("Compact · AI turn", traits: .fixedLayout(width: 320, height: 600)) {
    TablePreview(activeOpponent: 8)
  }
  #Preview("Compact · Larger Text", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview().environment(\.dynamicTypeSize, .accessibility3)
  }
  #Preview("Pass this turn", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview(canPass: true)
  }
  #Preview("Pass this turn · Dark", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview(canPass: true).preferredColorScheme(.dark)
  }
  #Preview("Your last draw", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview(finalDraw: true)
  }
  #Preview("Your last draw · Dark", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview(finalDraw: true).preferredColorScheme(.dark)
  }
  #Preview("Opponent’s last draw", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(activeOpponent: 3, finalDraw: true)
  }
  #Preview("iPhone · Landscape", traits: .fixedLayout(width: 724, height: 354)) {
    TablePreview(activeOpponent: 7)
  }
  #Preview("iPad · Portrait", traits: .fixedLayout(width: 820, height: 1130)) {
    TablePreview()
  }
  #Preview("iPad · Landscape", traits: .fixedLayout(width: 1194, height: 790)) {
    TablePreview(activeOpponent: 6)
  }
  #Preview("iPad · Narrow window", traits: .fixedLayout(width: 500, height: 740)) {
    TablePreview(canPass: true)
  }
  #Preview("Expanded", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(activeOpponent: 3)
  }
  #Preview("Duo · Fold transition", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(showsPosePicker: true)
  }
#endif
