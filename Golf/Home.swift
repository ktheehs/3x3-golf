import SwiftUI

extension Color {
  init(rgb: Int) {
    self.init(
      red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
      blue: Double(rgb & 255) / 255)
  }
  static let pine = Color(rgb: 0x173E32)
  static let fairway = Color(rgb: 0x35674F)
  static let ivory = Color(rgb: 0xFAF7ED)
  static let sage = Color(rgb: 0xC1D4B9)
  static let sand = Color(rgb: 0xDFD1B4)
  static let gold = Color(rgb: 0xE5C384)
  static let berry = Color(rgb: 0xAB3546)
}

struct Primary: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 54)
      .foregroundStyle(Color.ivory).background(Color.pine, in: Capsule())
      .opacity(configuration.isPressed ? 0.75 : 1)
  }
}

private struct Fairway: View {
  var body: some View {
    Canvas { canvas, size in
      let w = size.width
      let h = size.height
      let evening = Calendar.current.component(.hour, from: Date()) >= 17
      canvas.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .linearGradient(
          Gradient(colors: [evening ? Color.sand : Color(rgb: 0xC4DCD6), Color.ivory]),
          startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.75)))
      canvas.fill(
        Path(ellipseIn: CGRect(x: w * 0.73, y: h * 0.27, width: 54, height: 54)),
        with: .color(.ivory))
      func hill(_ y: CGFloat, _ mid: CGFloat, _ end: CGFloat, _ color: Color) {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * y))
        p.addQuadCurve(to: CGPoint(x: w, y: h * end), control: CGPoint(x: w / 2, y: h * mid))
        p.addLine(to: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: 0, y: h))
        canvas.fill(p, with: .color(color))
      }
      hill(0.57, 0.33, 0.7, .sage)
      hill(0.7, 0.49, 0.52, Color(rgb: 0x7FA184))
      for i in 0..<19 {
        let x = w * CGFloat(i) / 18
        if x > w * 0.23 && x < w * 0.86 { continue }
        let height = CGFloat(26 + i * 31 % 38)
        canvas.fill(
          Path(ellipseIn: CGRect(x: x - 9, y: h * 0.68 - height, width: 18, height: height + 16)),
          with: .color(.fairway))
      }
      hill(0.62, 0.75, 0.58, .fairway)
      hill(0.84, 0.59, 0.71, Color(rgb: 0xA5BD80))
      let x = w * 0.66
      let y = h * 0.78
      canvas.fill(
        Path(ellipseIn: CGRect(x: x - 10, y: y - 2, width: 20, height: 4)), with: .color(.pine))
      canvas.fill(Path(CGRect(x: x, y: y - 73, width: 2, height: 73)), with: .color(.ivory))
      var flag = Path()
      flag.addLines([
        CGPoint(x: x + 2, y: y - 73), CGPoint(x: x + 32, y: y - 65), CGPoint(x: x + 2, y: y - 55),
      ])
      canvas.fill(flag, with: .color(.berry))
      hill(0.77, 0.92, 0.85, .pine)
      hill(0.91, 1.03, 0.88, .ivory)
    }.accessibilityHidden(true)
  }
}

struct Home: View {
  let game: Game?
  @Binding var page: Page
  @Binding var panel: Panel?
  var body: some View {
    GeometryReader { geo in
      ScrollView {
        ZStack(alignment: .topTrailing) {
          Fairway()
          VStack(spacing: 0) {
            Text("3×3").font(.system(size: 76, weight: .medium, design: .serif)).tracking(-4)
            Text("GOLF").font(.system(size: 16, weight: .semibold, design: .serif)).tracking(9)
              .padding(.leading, 9)
          }.frame(maxWidth: .infinity).padding(.top, 18).accessibilityLabel("3 by 3 Golf")
          Button {
            panel = .settings
          } label: {
            Image(systemName: "gearshape").frame(width: 44, height: 44).background(
              .white.opacity(0.5), in: Circle())
          }.accessibilityLabel("Settings").padding()
        }.frame(height: max(300, geo.size.height * 0.51))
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
        }.frame(maxWidth: 380).padding(28)
      }
    }.foregroundStyle(Color.pine)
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
        Section {
          Button("Start game") { if existing { confirm = true } else { begin() } }
            .buttonStyle(Primary()).listRowBackground(Color.clear)
        } header: {
          Text("Nine holes  ·  Two decks")
        }
      }.scrollContentBackground(.hidden).background(Color.ivory)
        .navigationTitle("New game").toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Back", action: back) }
        }
        .confirmationDialog(
          "Replace your unfinished game?", isPresented: $confirm, titleVisibility: .visible
        ) {
          Button("Replace game", role: .destructive, action: begin)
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
  @AppStorage("sounds") private var sounds = true
  @AppStorage("haptics") private var haptics = true
  @AppStorage("speed") private var speed = 0.55
  @AppStorage("contrast") private var contrast = false
  @AppStorage("alternate") private var alternate = false
  @State private var confirm = false
  var body: some View {
    Form {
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
          "Delete all completed games and records?", isPresented: $confirm,
          titleVisibility: .visible
        ) {
          Button("Delete history", role: .destructive, action: reset)
        }
      if let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
        Section {
          LabeledContent("Build", value: buildNumber)
            .monospacedDigit()
        }
      }
    }.scrollContentBackground(.hidden).background(Color.ivory).navigationTitle("Settings")
  }
}

struct Rules: View {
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
          match([1, 4], rank: "7", label: "2 or 3 together vertically", points: "0")
          match([0, 1, 3, 4], rank: "6", label: "4 in a 2 × 2 square", points: "−10")
        }

        Divider()
        illustratedRule("Last turn", image: "RulesFlag") {
          Text("When all 9 are up for one player, everyone else takes one final turn, then flips all hidden cards.")
        }
      }
      .foregroundStyle(Color.pine)
      .frame(maxWidth: 520, alignment: .leading)
      .padding(22)
      .frame(maxWidth: .infinity)
    }
    .background(Color.ivory)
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
      Image(image).resizable().scaledToFit().frame(width: 86).accessibilityHidden(true)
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
                .foregroundStyle(Color.ivory)
                .frame(width: 16, height: 19)
                .background(matched ? Color.pine : Color.sage.opacity(0.5),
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
