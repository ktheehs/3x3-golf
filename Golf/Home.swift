import SwiftUI
import UIKit

private extension UIColor {
  convenience init(rgb: Int, alpha: CGFloat = 1) {
    self.init(
      red: CGFloat(rgb >> 16) / 255,
      green: CGFloat((rgb >> 8) & 255) / 255,
      blue: CGFloat(rgb & 255) / 255,
      alpha: alpha)
  }
}

extension Color {
  init(rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
  init(light: Int, lightAlpha: CGFloat = 1, dark: Int, darkAlpha: CGFloat = 1) {
    self.init(
      uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
          ? UIColor(rgb: dark, alpha: darkAlpha)
          : UIColor(rgb: light, alpha: lightAlpha)
      })
  }

  // Fixed brand swatches.
  static let pine = Color(rgb: 0x173E32)
  static let fairway = Color(rgb: 0x35674F)
  static let ivory = Color(rgb: 0xFAF7ED)
  static let sage = Color(rgb: 0xC1D4B9)
  static let sand = Color(rgb: 0xDFD1B4)
  static let gold = Color(rgb: 0xE5C384)
  static let berry = Color(rgb: 0xAB3546)

  // Clubhouse chrome (Home, Setup, Settings, Rules, Results, Scorecard, Records).
  static let canvas = Color(light: 0xFAF7ED, dark: 0x10221C)
  static let surface = Color(light: 0xFFFFFF, lightAlpha: 0.65, dark: 0x1B352C, darkAlpha: 0.90)
  static let groupedSurface = Color(light: 0xFFFFFF, dark: 0x1B352C, darkAlpha: 0.95)
  static let surfaceSelected = Color(light: 0xC1D4B9, dark: 0x2A5243)
  static let ink = Color(light: 0x173E32, dark: 0xECE7DA)
  static let accent = Color(light: 0x173E32, dark: 0xC1D4B9)
  static let onAccent = Color(light: 0xFAF7ED, dark: 0x10221C)
  static let fairwayText = Color(light: 0x35674F, dark: 0x9BC4A6)
  static let settingsButtonFill = Color(
    light: 0xFFFFFF, lightAlpha: 0.50, dark: 0x10221C, darkAlpha: 0.55)
  static let scorecardBestFill = Color(
    light: 0xE5C384, lightAlpha: 0.50, dark: 0xE5C384, darkAlpha: 0.30)
  static let rulesIllustrationBackdrop = Color(
    light: 0xFAF7ED, lightAlpha: 0, dark: 0xE8E1CE, darkAlpha: 0.90)

  // Live table and playing cards.
  static let tableFelt = Color(light: 0x35674F, dark: 0x1B3A2E)
  static let boardWell = Color(
    light: 0x173E32, lightAlpha: 0.48, dark: 0x0B1B15, darkAlpha: 0.68)
  static let cardFace = Color(light: 0xFAF7ED, dark: 0xDDD5C1)
  static let cardBack = Color(light: 0x173E32, dark: 0x19382D)
  static let cardBorder = Color(
    light: 0xDFD1B4, lightAlpha: 0.80, dark: 0xBCAE92, darkAlpha: 0.65)
  static let cardRed = Color(light: 0xAB3546, dark: 0x9B283A)
  static let cardRedContrast = Color(light: 0x970021, dark: 0x8A001E)
  static let cardBlack = Color(light: 0x173E32, dark: 0x123026)
  static let tableText = Color(light: 0xFAF7ED, dark: 0xEAE4D3)
  static let tableMuted = Color(light: 0xC1D4B9, dark: 0xA9BEA2)
  static let tableGold = Color(light: 0xE5C384, dark: 0xCFA968)
  static let onTableGold = Color(light: 0x173E32, dark: 0x132B23)
  static let tableBerry = Color(light: 0xAB3546, dark: 0x942A3A)
  static let tableActiveTile = Color(light: 0x173E32, dark: 0x0F241D)
}

struct Primary: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 54)
      .foregroundStyle(Color.onAccent).background(Color.accent, in: Capsule())
      .opacity(configuration.isPressed ? 0.75 : 1)
  }
}

private struct Fairway: View {
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    let night = colorScheme == .dark
    Canvas { canvas, size in
      let w = size.width
      let h = size.height
      let evening = Calendar.current.component(.hour, from: Date()) >= 17
      let skyTop = night ? Color(rgb: 0x0D1E22) : (evening ? Color.sand : Color(rgb: 0xC4DCD6))
      let skyBottom = night ? Color(rgb: 0x1D3A34) : Color.ivory
      canvas.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .linearGradient(
          Gradient(colors: [skyTop, skyBottom]),
          startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.75)))
      if night {
        let stars: [(CGFloat, CGFloat, CGFloat, Double)] = [
          (0.11, 0.14, 2.2, 0.60), (0.24, 0.08, 1.8, 0.45), (0.37, 0.22, 1.6, 0.40),
          (0.55, 0.10, 2.0, 0.55), (0.66, 0.18, 1.5, 0.35), (0.87, 0.12, 2.2, 0.50),
          (0.16, 0.34, 1.5, 0.35), (0.44, 0.37, 1.8, 0.30), (0.91, 0.32, 1.6, 0.40),
        ]
        for (sx, sy, diameter, opacity) in stars {
          canvas.fill(
            Path(
              ellipseIn: CGRect(
                x: w * sx, y: h * sy, width: diameter, height: diameter)),
            with: .color(Color(rgb: 0xEAE4CF).opacity(opacity)))
        }
        canvas.fill(
          Path(ellipseIn: CGRect(x: w * 0.73 - 14, y: h * 0.27 - 14, width: 82, height: 82)),
          with: .color(Color(rgb: 0xE5DFC8).opacity(0.14)))
      }
      canvas.fill(
        Path(ellipseIn: CGRect(x: w * 0.73, y: h * 0.27, width: 54, height: 54)),
        with: .color(night ? Color(rgb: 0xEAE4CF) : .ivory))
      func hill(_ y: CGFloat, _ mid: CGFloat, _ end: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * y))
        p.addQuadCurve(to: CGPoint(x: w, y: h * end), control: CGPoint(x: w / 2, y: h * mid))
        p.addLine(to: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: 0, y: h))
        canvas.fill(p, with: .color(color))
      }
      hill(0.57, 0.33, 0.7, night ? Color(rgb: 0x24433B) : .sage)
      hill(0.7, 0.49, 0.52, night ? Color(rgb: 0x1D372F) : Color(rgb: 0x7FA184))
      let treeColor = night ? Color(rgb: 0x132821) : Color.fairway
      for i in 0..<19 {
        let x = w * CGFloat(i) / 18
        if x > w * 0.23 && x < w * 0.86 { continue }
        let height = CGFloat(26 + i * 31 % 38)
        canvas.fill(
          Path(ellipseIn: CGRect(x: x - 9, y: h * 0.68 - height, width: 18, height: height + 16)),
          with: .color(treeColor))
      }
      hill(0.62, 0.75, 0.58, night ? Color(rgb: 0x173128) : .fairway)
      hill(0.84, 0.59, 0.71, night ? Color(rgb: 0x1E3B2F) : Color(rgb: 0xA5BD80))
      let x = w * 0.66
      let y = h * 0.78
      canvas.fill(
        Path(ellipseIn: CGRect(x: x - 10, y: y - 2, width: 20, height: 4)),
        with: .color(night ? Color(rgb: 0x091512) : .pine))
      canvas.fill(
        Path(CGRect(x: x, y: y - 73, width: 2, height: 73)),
        with: .color(night ? Color(rgb: 0xD8D1C0) : .ivory))
      var flag = Path()
      flag.addLines([
        CGPoint(x: x + 2, y: y - 73), CGPoint(x: x + 32, y: y - 65), CGPoint(x: x + 2, y: y - 55),
      ])
      canvas.fill(flag, with: .color(night ? Color(rgb: 0x9C3343) : .berry))
      hill(0.77, 0.92, 0.85, night ? Color(rgb: 0x0F221C) : .pine)
      hill(0.91, 1.03, 0.88, night ? Color(rgb: 0x10221C) : .ivory)
    }.accessibilityHidden(true)
  }
}

struct Home: View {
  let game: Game?
  @Binding var page: Page
  @Binding var panel: Panel?
  var body: some View {
    GeometryReader { geo in
      let spacious = geo.size.width >= 600 && geo.size.height >= 650
      let landscape = TablePaneLayout.isCompactLandscape(geo.size)
      let heroHeight = landscape
        ? geo.size.height : (spacious ? geo.size.height * 0.61 : max(300, geo.size.height * 0.51))
      let layout = landscape
        ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 8))
      ScrollView {
        layout {
          ZStack(alignment: .topTrailing) {
            Fairway()
            VStack(spacing: 0) {
              Text("3×3")
                .font(.system(size: spacious ? 108 : 76, weight: .medium, design: .serif))
                .tracking(-4)
              Text("GOLF")
                .font(.system(size: spacious ? 22 : 16, weight: .semibold, design: .serif))
                .tracking(9)
                .padding(.leading, 9)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, spacious ? heroHeight * 0.09 : 18)
            .accessibilityLabel("3 by 3 Golf")
            Button {
              panel = .settings
            } label: {
              Image(systemName: "gearshape").frame(width: 44, height: 44).background(
                Color.settingsButtonFill, in: Circle())
            }.accessibilityLabel("Settings").padding()
          }
          .frame(width: landscape ? geo.size.width * 0.45 : nil, height: heroHeight)
          VStack(spacing: 18) {
            if let game {
              let label =
                game.finished && game.hole == 9
                ? "View results" : "Continue  ·  Hole \(game.hole) of 9"
              Button(label) { page = .table }.buttonStyle(Primary())
                .accessibilityIdentifier("continueGame")
              Button("New game") { page = .setup }.font(.headline)
            } else {
              Button("New game") { page = .setup }.buttonStyle(Primary())
            }
            Divider()
            HStack {
              link("Statistics", "chart.bar") { page = .stats }
              link("History", "clock") { page = .history }
              link("Rules", "book.closed") { panel = .rules }
            }
          }
          .frame(maxWidth: spacious ? 460 : 380)
          .padding(landscape ? 16 : 28)
          .frame(maxWidth: .infinity)
        }
      }
    }.foregroundStyle(Color.ink)
  }
  private func link(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 8) {
        Image(systemName: icon)
        Text(title).font(.subheadline)
      }
      .frame(maxWidth: .infinity, minHeight: 64)
    }
  }
}

struct Setup: View {
  let existing: Bool
  let back: () -> Void
  let start: (Game) -> Void
  @AppStorage("name") private var name = "You"
  @State private var count = 4
  @State private var level = Difficulty.medium
  @State private var levels = Array(repeating: Difficulty.medium, count: 8)
  @State private var names = [
    "Jimbob Jr", "Gorfy Jr", "Bobra Jr", "Bobandy", "Bobra", "Jimrick", "Bobbi Jr",
    "Ol' Reggie", "Galfy Jr", "Biggs Jr", "Wedge", "Reggie", "Billard Jr", "Bobbins",
    "Barb Jr", "Gerfy Jr", "Guggins", "Marv",
  ].shuffled()
  @State private var confirm = false
  var body: some View {
    NavigationStack {
      Form {
        Section("Your name") { TextField("You", text: $name) }
          .listRowBackground(Color.groupedSurface)
        Section("Computer opponents") {
          Picker("Players", selection: $count) {
            ForEach(3...8, id: \.self) { Text("\($0)").tag($0) }
          }.pickerStyle(.segmented)
          Picker("Difficulty", selection: $level) {
            ForEach(Difficulty.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
          }.pickerStyle(.segmented).onChange(of: level) { _, value in
            levels = Array(repeating: value, count: 8)
          }
          DisclosureGroup("Customize opponents") {
            ForEach(0..<count, id: \.self) { i in
              Picker(names[i], selection: $levels[i]) {
                ForEach(Difficulty.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
              }
            }
          }
        }
        .listRowBackground(Color.groupedSurface)
        Section {
          Button("Start game") { if existing { confirm = true } else { begin() } }
            .buttonStyle(Primary()).listRowBackground(Color.clear)
            .confirmationDialog(
              "Replace your unfinished game?", isPresented: $confirm, titleVisibility: .visible
            ) {
              Button("Replace game", role: .destructive, action: begin)
            }
        } header: {
          Text("Nine holes  ·  Two decks")
        }
      }.scrollContentBackground(.hidden).background(Color.canvas)
        .navigationTitle("New game").toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Back", action: back) }
        }
    }
  }
  private func begin() {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    start(
      Game(
        names: [trimmed.isEmpty ? "You" : String(trimmed.prefix(18))] + Array(names.prefix(count)),
        difficulties: [.medium] + Array(levels.prefix(count))))
  }
}

struct SettingsView: View {
  let reset: () -> Void
  @AppStorage("appearance") private var appearance = Appearance.system
  @AppStorage("sounds") private var sounds = true
  @AppStorage("haptics") private var haptics = true
  @AppStorage("speed") private var speed = 0.55
  @AppStorage("contrast") private var contrast = false
  @AppStorage("alternate") private var alternate = false
  @State private var confirm = false
  var body: some View {
    Form {
      Section {
        Picker("Appearance", selection: $appearance) {
          ForEach(Appearance.allCases) { option in
            Text(option.label).tag(option)
          }
        }
        Toggle("Sound effects", isOn: $sounds)
        Toggle("Haptics", isOn: $haptics)
        Toggle("High contrast", isOn: $contrast)
        Toggle("Alternate card backs", isOn: $alternate)
        Picker("Opponent speed", selection: $speed) {
          Text("Relaxed").tag(1.0)
          Text("Regular").tag(0.55)
          Text("Fast").tag(0.18)
        }
        Button("Clear history and statistics", role: .destructive) { confirm = true }
          .confirmationDialog(
            "Delete completed games and records from this device and synced devices?", isPresented: $confirm,
            titleVisibility: .visible
          ) {
            Button("Delete history", role: .destructive, action: reset)
          }
      }
      .listRowBackground(Color.groupedSurface)
      if let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
        Section {
          LabeledContent("Build", value: buildNumber)
            .monospacedDigit()
        }
        .listRowBackground(Color.groupedSurface)
      }
    }.scrollContentBackground(.hidden).background(Color.canvas).navigationTitle("Settings")
  }
}

struct Rules: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        Text("Lowest total after 9 holes wins.")
          .font(.system(.title2, design: .serif).bold())
        Text("Start with 9 cards face down. No peeking.")

        Divider()
        illustratedRule("Your turn", image: "RulesDraw") {
          Text("Draw from either pile. Replace any card with your draw face up.")
          Text("Drew from stock? You can discard it and flip a hidden card instead. You may skip the flip on your last hidden card.")
        }

        Divider()
        VStack(alignment: .leading, spacing: 10) {
          Text("Scoring").font(.system(.title3, design: .serif).bold())
          Text("**K** = 0   **A** = 1   **J / Q** = 10")
          Text("2–10 score face value.")
          Text("Same rank, any suit. Use each card once for the lowest score.")
          match([1, 4], rank: "7", label: "2 together vertically", points: "0")
          Text("If all 3 cards in a column match, only one pair scores zero. Count the third card.")
          match([0, 1, 3, 4], rank: "6", label: "4 in a 2 × 2 square", points: "−10")
        }

        Divider()
        illustratedRule("Last turn", image: "RulesFlag") {
          Text("When all 9 are up for one player, everyone else takes one final turn, then flips all hidden cards.")
        }
      }
      .foregroundStyle(Color.ink)
      .frame(maxWidth: 520, alignment: .leading)
      .padding(22)
      .frame(maxWidth: .infinity)
    }
    .background(Color.canvas)
    .navigationTitle("Rules")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func illustratedRule<Content: View>(
    _ title: String, image: String, @ViewBuilder content: () -> Content
  ) -> some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading))
      : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
    return layout {
      Image(image).resizable().scaledToFit().frame(width: 86)
        .padding(colorScheme == .dark ? 6 : 0)
        .background(Color.rulesIllustrationBackdrop, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 7) {
        Text(title).font(.system(.title3, design: .serif).bold())
        content()
      }.fixedSize(horizontal: false, vertical: true)
    }
  }

  private func match(_ slots: Set<Int>, rank: String, label: String, points: String) -> some View {
    HStack(spacing: 12) {
      Grid(horizontalSpacing: 3, verticalSpacing: 3) {
        ForEach(0..<3, id: \.self) { row in
          GridRow {
            ForEach(0..<3, id: \.self) { column in
              let matched = slots.contains(row * 3 + column)
              Text(matched ? rank : "")
                .font(.system(size: 13, weight: .bold, design: .serif))
                .foregroundStyle(Color.onAccent)
                .frame(width: 16, height: 19)
                .background(matched ? Color.accent : Color.surfaceSelected.opacity(0.5),
                            in: RoundedRectangle(cornerRadius: 3))
            }
          }
        }
      }.accessibilityHidden(true)
      Text(label).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      Text(points).bold().monospacedDigit()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(label) scores \(points) points")
  }
}

#if DEBUG
  #Preview("Home · Light", traits: .fixedLayout(width: 390, height: 844)) {
    Home(game: nil, page: .constant(.home), panel: .constant(nil))
      .background(Color.canvas)
      .tint(Color.accent)
      .preferredColorScheme(.light)
  }
  #Preview("Home · Dark", traits: .fixedLayout(width: 390, height: 844)) {
    Home(game: nil, page: .constant(.home), panel: .constant(nil))
      .background(Color.canvas)
      .tint(Color.accent)
      .preferredColorScheme(.dark)
  }
#endif
