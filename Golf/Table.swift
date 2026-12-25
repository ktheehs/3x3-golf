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
  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .footnote) private var opponentScale: CGFloat = 1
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
      Group {
        if let division = activeDivision(in: proxy) {
          foldedTable(size: proxy.size, division: division)
        } else {
          flatTable(size: proxy.size)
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

  private func activeDivision(in proxy: GeometryProxy) -> CGRect? {
    if #available(iOS 27.1, *) {
      return proxy.reservedRegions(kind: .division)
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

  @ViewBuilder
  private func flatTable(size: CGSize) -> some View {
    let narrow = size.width < 600
    let inset: CGFloat = narrow ? 14 : 28
    let width = size.width - inset * 2
    if typeSize >= .xxLarge || size.height < 440 {
      ScrollView {
        VStack(spacing: 12) {
          tableHeading(width: width, narrow: narrow)
          playArea(width: width, height: size.height, narrow: narrow)
            .padding(.horizontal, inset)
            .padding(.bottom, 16)
        }
      }
    } else {
      VStack(spacing: 0) {
        tableHeading(width: width, narrow: narrow)
        GeometryReader { viewport in
          ScrollView {
            playArea(width: width, height: viewport.size.height, narrow: narrow)
              .padding(.horizontal, inset)
              .padding(.vertical, 12)
              .frame(maxWidth: .infinity, minHeight: viewport.size.height)
          }
          .scrollBounceBehavior(.basedOnSize)
        }
      }
    }
  }

  @ViewBuilder
  fileprivate func foldedTable(size: CGSize, division: CGRect) -> some View {
    let inset: CGFloat = 14
    if division.height > division.width {
      let controlsWidth = size.width - division.maxX
      HStack(spacing: 0) {
        ScrollView {
          VStack(spacing: 16) {
            header
            humanBoard(maxWidth: 430, cardAspectRatio: 0.96)
          }
          .padding(inset)
          .frame(minHeight: size.height, alignment: .top)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: division.minX)

        Color.clear.frame(width: division.width).accessibilityHidden(true)

        ScrollView {
          VStack(spacing: 16) {
            opponentField(width: max(1, controlsWidth - inset * 2), narrow: true)
            Spacer(minLength: 0)
            actionPanel.frame(maxWidth: 360)
              .frame(maxWidth: .infinity, alignment: .trailing)
          }
          .padding(inset)
          .frame(minHeight: size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: controlsWidth)
      }
    } else {
      let width = max(1, size.width - inset * 2)
      let topHeight = division.minY
      let bottomHeight = size.height - division.maxY
      let boardWidth = min(width * 0.58, 430)
      VStack(spacing: 0) {
        ScrollView {
          tableHeading(width: width, narrow: size.width < 600)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: topHeight)

        Color.clear.frame(height: division.height).accessibilityHidden(true)

        HStack(spacing: 12) {
          ScrollView {
            humanBoard(maxWidth: boardWidth, cardAspectRatio: 1.06)
              .padding(.vertical, inset)
          }
          .scrollBounceBehavior(.basedOnSize)
          .frame(width: boardWidth)

          ScrollView {
            actionPanel
              .frame(maxWidth: 360)
              .frame(maxWidth: .infinity, alignment: .trailing)
              .padding(.vertical, inset)
              .frame(minHeight: bottomHeight, alignment: .bottom)
          }
          .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, inset)
        .frame(height: bottomHeight)
      }
    }
  }

  private func tableHeading(width: CGFloat, narrow: Bool) -> some View {
    VStack(spacing: 10) {
      header
      opponentField(width: width, narrow: narrow)
    }
    .frame(width: width)
    .frame(maxWidth: .infinity)
    .padding(.top, narrow ? 16 : 28)
    .padding(.bottom, 8)
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.ivory.opacity(0.12)).frame(height: 1)
    }
  }

  @ViewBuilder
  private func playArea(width: CGFloat, height: CGFloat, narrow: Bool) -> some View {
    if narrow {
      let boardWidth = min(width, max(278, (height - 178) * 1.06), 430)
      VStack(spacing: 12) {
        humanBoard(maxWidth: boardWidth, cardAspectRatio: 1.06)
        actionPanel
      }
    } else {
      let boardWidth = min(width * 0.62, max(310, (height - 90) * 0.88), 540)
      HStack(spacing: 24) {
        humanBoard(maxWidth: boardWidth, cardAspectRatio: 0.88)
          .frame(width: boardWidth)
        actionPanel.frame(maxWidth: 360)
      }
      .frame(maxWidth: .infinity)
    }
  }

  private var header: some View {
    HStack(spacing: 10) {
      Button(action: menu) {
        Image(systemName: "line.3.horizontal")
          .font(.title3.weight(.semibold))
          .foregroundStyle(Color.ivory)
          .frame(minWidth: 50, minHeight: 50)
          .background(Color.ivory.opacity(0.14), in: Circle())
      }
      .accessibilityLabel("Menu")

      if game.final && !game.finished {
        finalTurnBanner
      } else {
        VStack(alignment: .leading, spacing: 2) {
          Text("3×3 GOLF")
            .font(.system(.footnote, design: .rounded).bold())
            .tracking(1.2)
            .foregroundStyle(Color.sage)
          Text("Hole \(game.hole) of 9")
            .font(.system(.title, design: .serif).weight(.semibold))
            .foregroundStyle(Color.ivory)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      Button(action: scores) {
        VStack(spacing: 0) {
          Text("SCORE").font(.footnote.bold())
          Text("\(human.total)").font(.system(.title2, design: .serif).bold())
            .monospacedDigit()
        }
        .foregroundStyle(Color.ivory)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(minWidth: 60, minHeight: 50)
        .background(Color.ivory.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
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
    .foregroundStyle(Color.pine)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 9)
    .padding(.vertical, 6)
    .background(Color.gold, in: RoundedRectangle(cornerRadius: 12))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  private func opponentField(width: CGFloat, narrow: Bool) -> some View {
    let seats = 1..<game.players.count
    let gap: CGFloat = 6
    let minimumTileWidth = (narrow ? 67 : 88) * opponentScale
    let seatsPerRow = max(1, Int((width + gap) / (minimumTileWidth + gap)))
    let rows = (seats.count + seatsPerRow - 1) / seatsPerRow
    let columns = max(1, (seats.count + rows - 1) / max(1, rows))
    return VStack(alignment: .leading, spacing: 5) {
      Text("THE FIELD")
        .font(.system(.footnote, design: .rounded).bold())
        .tracking(1)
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
    .frame(maxWidth: CGFloat(columns) * 144 * opponentScale + CGFloat(columns - 1) * gap)
    .frame(maxWidth: .infinity)
  }

  private func opponentTile(_ player: Player, index: Int) -> some View {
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
        .font(.system(size: 14 * opponentScale, design: .rounded))
        .foregroundStyle(lastDraw ? Color.pine : (active ? Color.gold : Color.ivory))
        .padding(.horizontal, 5)

        Grid(horizontalSpacing: 1.5 * opponentScale, verticalSpacing: 2 * opponentScale) {
          ForEach(0..<3, id: \.self) { row in
            GridRow {
              ForEach(0..<3, id: \.self) { column in
                let slot = player.grid[row * 3 + column]
                Text(slot.up ? slot.card.label : "·")
                  .font(
                    .system(size: (active ? 15 : 12) * opponentScale, weight: .bold, design: .serif)
                  )
                  .foregroundStyle(slot.up ? Color.pine : Color.sage)
                  .frame(
                    width: (active ? 21 : 18) * opponentScale,
                    height: (active ? 18 : 15) * opponentScale
                  )
                  .background(
                    slot.up ? Color.ivory : Color.pine, in: RoundedRectangle(cornerRadius: 3)
                  )
                  .contentTransition(.numericText())
              }
            }
          }
        }
        .frame(height: 58 * opponentScale)
      }
      .padding(.vertical, 4)
      .frame(maxWidth: .infinity)
      .background(
        lastDraw ? Color.gold : (active ? Color.pine : Color.ivory.opacity(0.13)),
        in: outline
      )
      .overlay {
        outline.strokeBorder(
          active ? Color.gold : Color.ivory.opacity(0.18),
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
            Color.sage)
          Text(
            isHumanTurn
              ? (mustFlip
                ? "Flip a hidden card" : (game.held == nil ? "Draw a card" : "Choose a card"))
              : (game.finished ? "Hole complete" : "\(game.players[game.current].name) is playing")
          )
          .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(Color.ivory)
        }
        Spacer()
        if !human.breakdown.squares.isEmpty {
          Text("−10 Square").font(.subheadline.bold()).foregroundStyle(Color.gold)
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

  private var actionPanel: some View {
    VStack(spacing: 8) {
      if isHumanTurn, let held = game.held {
        HStack(spacing: 9) {
          PlayingCard(
            card: held, faceUp: true, compact: true, alternate: alternate, contrast: contrast
          )
          .frame(width: 56, height: 70)
          .draggable("golf-\(held.id)")
          VStack(alignment: .leading, spacing: 4) {
            Text("\(held.label)\(held.suit) in hand")
              .font(.headline)
              .accessibilityIdentifier("heldCard")
            Text("Tap or drag to replace").font(.subheadline)
          }
          .foregroundStyle(Color.ivory)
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
            .font(.headline)
            .foregroundStyle(Color.ivory)
            .frame(maxWidth: .infinity, minHeight: 44).padding(.horizontal, 8)
            .background(Color.gold.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
          }
          .buttonStyle(.plain)
          .accessibilityHint(
            game.final
              ? "Reveal all remaining cards."
              : "Discard the stock card before choosing your next action.")
        }
      } else if isHumanTurn && mustFlip {
        Text("Select any face-down card to reveal it.").font(.body).foregroundStyle(
          Color.ivory)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) { drawPiles }
          VStack(spacing: 8) { drawPiles }
        }
      }
      if isHumanTurn && game.legal.contains(.pass) {
        Button {
          play(.pass)
        } label: {
          Text("Pass this turn").font(.headline)
            .foregroundStyle(Color.ivory).frame(maxWidth: .infinity, minHeight: 44)
        }.buttonStyle(.plain)
      }
      if game.finished {
        HStack(spacing: 6) {
          Image(systemName: "flag.fill")
          Text("Hole complete · revealing results…")
        }
        .font(.headline).foregroundStyle(Color.gold)
        .frame(maxWidth: .infinity).padding(.vertical, 8)
      }
    }
  }

  @ViewBuilder private var drawPiles: some View {
    pileButton(
      title: "Stock", symbol: "square.stack.3d.up.fill", move: .stock,
      enabled: isHumanTurn && game.legal.contains(.stock), hidden: true)
    pileButton(
      title: "Discard", symbol: "arrow.uturn.down", move: .discardPile,
      enabled: isHumanTurn && game.legal.contains(.discardPile), hidden: false)
  }

  private func pileButton(title: String, symbol: String, move: Move, enabled: Bool, hidden: Bool)
    -> some View
  {
    let lastDraw = enabled && game.isAwaitingFinalDraw
    return Button {
      if enabled { play(move) }
    } label: {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) {
          pileArtwork(symbol: symbol, hidden: hidden)
          pileText(title: title, hidden: hidden)
            .fixedSize(horizontal: true, vertical: false)
        }
        VStack(spacing: 6) {
          pileArtwork(symbol: symbol, hidden: hidden)
          pileText(title: title, hidden: hidden, alignment: .center)
            .multilineTextAlignment(.center)
        }
      }
      .foregroundStyle(lastDraw ? Color.pine : (enabled ? Color.ivory : Color.ivory.opacity(0.72)))
      .padding(8)
      .frame(maxWidth: .infinity)
      .background(
        lastDraw ? Color.gold : (enabled ? Color.ivory.opacity(0.1) : Color.ivory.opacity(0.045)),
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
      .frame(width: 46, height: 58)
    } else {
      Image(systemName: symbol)
        .font(.title3)
        .frame(width: 46, height: 58)
        .background(Color.ivory.opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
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
        .disabled(onTap == nil || !interactive)
        .accessibilityLabel(
          cardDescription(slot, index: index, matched: highlighted.contains(index))
        )
        .accessibilityHint(onTap == nil || !interactive ? "" : "Tap to play this card.")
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
            .stroke(Color.gold.opacity(contrast ? 0.9 : 0.62), lineWidth: 1)
            .padding(side * 0.07)

          Grid(horizontalSpacing: side * 0.13, verticalSpacing: side * 0.13) {
            ForEach(0..<3, id: \.self) { row in
              GridRow {
                ForEach(0..<3, id: \.self) { column in
                  Circle().fill(Color.sage.opacity(contrast ? 0.95 : 0.8))
                    .frame(width: side * 0.055, height: side * 0.055)
                    .opacity(row == 1 && column == 1 ? 0 : 1)
                }
              }
            }
          }
          Text(alternate ? "✦" : "G")
            .font(.system(size: side * 0.29, weight: .bold, design: .serif))
            .foregroundStyle(Color.gold)
            .padding(side * 0.025)
            .background(Color.pine, in: Circle())
        }
      }
    }
    .background(faceUp ? Color.ivory : Color.pine, in: outline)
    .overlay {
      outline.strokeBorder(
        faceUp ? Color.sand.opacity(0.8) : Color.gold.opacity(0.68), lineWidth: 1)
    }
    .accessibilityHidden(true)
  }

  private func cardColor(_ suit: String) -> Color {
    let red = suit == "♥" || suit == "♦"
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
    private let division: CGRect?

    init(activeOpponent: Int = 0, finalDraw: Bool = false, division: CGRect? = nil) {
      self.division = division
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
      }
      _game = State(initialValue: preview)
    }

    var body: some View {
      let table = Table(game: game, play: { game.play($0) }, menu: {}, scores: {})
      if let division {
        GeometryReader { proxy in
          table.foldedTable(size: proxy.size, division: division)
        }
        .background(Color.fairway)
      } else {
        table
      }
    }
  }

  #Preview("Compact", traits: .fixedLayout(width: 375, height: 700)) { TablePreview() }
  #Preview("Compact · AI turn", traits: .fixedLayout(width: 320, height: 600)) {
    TablePreview(activeOpponent: 8)
  }
  #Preview("Compact · Larger Text", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview().environment(\.dynamicTypeSize, .accessibility3)
  }
  #Preview("Your last draw", traits: .fixedLayout(width: 375, height: 700)) {
    TablePreview(finalDraw: true)
  }
  #Preview("Opponent’s last draw", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(activeOpponent: 3, finalDraw: true)
  }
  #Preview("Expanded", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(activeOpponent: 3)
  }
  #Preview("Duo · Book fold", traits: .fixedLayout(width: 800, height: 740)) {
    TablePreview(division: CGRect(x: 375, y: 0, width: 24, height: 740))
  }
  #Preview("Duo · Tabletop fold", traits: .fixedLayout(width: 660, height: 950)) {
    TablePreview(division: CGRect(x: 0, y: 445, width: 660, height: 24))
  }
#endif
