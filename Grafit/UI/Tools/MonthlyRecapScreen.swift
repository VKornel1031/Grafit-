import SwiftUI
import UIKit

private func monthName(_ m: YearMonth) -> String { m.firstDay.format("yyyy. MMMM") }
private func recapNumber(_ v: Double?) -> String { Fmt.avg(v) }

struct MonthlyRecapScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var selected: YearMonth?
    @State private var story = false
    @State private var revealed = false

    var body: some View {
        let current = YearMonth.current
        let month = selected ?? preferredRecapMonth(model.data, model.study, current: current)
        let recap = model.data.map { monthlyRecap($0, model.study, month: month) }
        let ongoing = month == current
        ToolPage {
            PeriodSwitcher(label: Fmt.capitalized(monthName(month)), previous: { selected = month.adding(months: -1) }, next: { selected = month.adding(months: 1) },
                           previousEnabled: month > current.adding(months: -23), nextEnabled: month < current)
            ToolHero(icon: "sparkles", title: ongoing ? "A havi előzetesed már elérhető." : "Nézd vissza ezt a hónapot.",
                     subtitle: ongoing ? "Nem kell megvárnod a hónap végét: a mostanáig mentett adataidból már ma megnézheted." : "Jegyek, előrelépések, határidők és saját tervek a mentett adataid alapján.") {
                Spacer().frame(height: 4)
                PillButton(text: "Összefoglaló megnyitása", icon: "play.fill", enabled: recap != nil) {
                    if revealed || !model.appearance.hideGrades { story = true }
                    else {
                        dialogs.show {
                            M3Dialog(title: "Havi adatok felfedése?", confirm: "Felfedés", onConfirm: { dialogs.dismiss(); revealed = true; story = true }, onDismiss: { dialogs.dismiss() }) {
                                Text("Az összefoglaló a rejtett jegyeidet és azok statisztikáit is megmutatja. Ez csak erre a megnyitásra vonatkozik.").m3(.bodyMedium)
                            }
                        }
                    }
                }
            }
            if recap == nil { ToolEmpty(icon: "icloud.and.arrow.down", text: "Előbb töltsd le az iskolai adataidat, vagy próbáld ki bemutató módban.") }
            ToolNote("Alapból az előző lezárt hónap nyílik meg, ha van hozzá mentett adat, egyébként a mostani havi előzetes. A folyamatban lévő hónap az új szinkronok után frissül.")
            ToolNote("Az összefoglaló kizárólag a mentett iskolai adatokból és saját terveidből készül. Nem tölt le külön adatokat, és nem hivatalos tanulmányi kimutatás.")
        }
        .onChange(of: model.appearance.hideGrades) { _ in revealed = false }
        .fullScreenCover(isPresented: $story) {
            if let recap { RecapStories(recap: recap, ongoing: ongoing, tokens: theme.tokens) { story = false }.environment(\.theme, theme) }
        }
    }
}

private struct RecapStories: View {
    let recap: MonthlyRecap
    let ongoing: Bool
    let tokens: [String: String]
    let onDismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var page = 0
    @State private var progress: Double = 0
    @State private var motion: Double = 0
    @State private var paused = false
    @State private var held = false
    @State private var share = false
    @State private var pressStart: Date?
    private let tick = Timer.publish(every: 1 / 30, on: .main, in: .common).autoconnect()

    private var playing: Bool { !paused && !held && !share && phase == .active && !reduce }

    var body: some View {
        let intro = tokens["primary"].flatMap { Color(css: $0) } ?? Color(hex: 0x4C2A69)
        let dark = tokens["background"].flatMap { Color(css: $0) } ?? Color(hex: 0x141319)
        let background = page == 0 || page == 7 ? intro : dark
        let fg = background.contrast
        GeometryReader { g in
            ZStack {
                background.ignoresSafeArea()
                StoryDecorations(phase: motion, page: page, color: fg).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        ForEach(0..<8, id: \.self) { i in
                            M3Progress(value: i < page ? 1 : i == page ? (page == 7 ? 1 : progress) : 0, color: fg, track: fg.opacity(0.22), height: 3)
                        }
                    }.padding(.top, 10)
                    HStack {
                        Text("grafit · A hónapod").m3(.titleMedium, .semibold).frame(maxWidth: .infinity, alignment: .leading)
                        IconButtonM3(icon: paused ? "play.fill" : "pause.fill", label: paused ? "Folytatás" : "Szünet", tint: fg) { paused.toggle() }
                        IconButtonM3(icon: "xmark", label: "Összefoglaló bezárása", tint: fg, action: onDismiss)
                    }
                    Text(monthName(recap.month) + (ongoing ? " · havi előzetes" : " · havi összefoglaló")).m3(.labelMedium).frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView {
                        VStack(spacing: 0) { storyPage(page, fg: fg, bg: background) }
                            .padding(.vertical, 32).frame(minHeight: g.size.height * 0.62)
                            .id(page).transition(.opacity)
                    }
                    .animation(.easeOut(duration: 0.45), value: page)
                    HStack {
                        TextLink(text: "Előző", enabled: page > 0, color: fg) { previous() }
                        Spacer()
                        Text("\(page + 1) / 8").m3(.labelSmall)
                        Spacer()
                        TextLink(text: page == 7 ? "Kész" : "Következő", color: fg) { if page == 7 { onDismiss() } else { next() } }
                    }
                }
                .padding(.horizontal, 22)
                .foregroundColor(fg)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                if pressStart == nil { pressStart = Date() }
                held = true
            }.onEnded { v in
                held = false
                let duration = Date().timeIntervalSince(pressStart ?? Date()); pressStart = nil
                if v.translation.width < -g.size.width * 0.15 { next() }
                else if v.translation.width > g.size.width * 0.15 { previous() }
                else if abs(v.translation.width) < 10 && abs(v.translation.height) < 10 && duration < 0.4 {
                    if v.location.x < g.size.width * 0.35 { previous() } else { next() }
                }
            })
        }
        .statusBarHidden(false)
        .onReceive(tick) { _ in
            guard playing else { return }
            motion = (motion + (1 / 30) / 16).truncatingRemainder(dividingBy: 1)
            if (1...6).contains(page) {
                progress += (1 / 30) / 7.5
                if progress >= 1 { progress = 0; page += 1 }
            }
        }
        .sheet(isPresented: $share) { RecapShareSheet(recap: recap) { share = false } }
    }

    private func next() { if page < 7 { page += 1; progress = 0 } }
    private func previous() { if page > 0 { page -= 1; progress = 0 } }

    @ViewBuilder private func storyPage(_ shown: Int, fg: Color, bg: Color) -> some View {
        switch shown {
        case 0:
            Image(systemName: "sparkles").font(.system(size: 64))
            Spacer().frame(height: 24)
            StoryTitle("Ez a te hónapod.")
            StoryText("Jegyek, apró sikerek és a saját ritmusod. Nézzük, mit hozott \(monthName(recap.month))!")
            Spacer().frame(height: 32)
            Button { next() } label: {
                Text("Indítás").m3(.labelLarge).frame(maxWidth: .infinity, minHeight: 44).foregroundColor(bg).background(Capsule().fill(fg))
            }.buttonStyle(.plain)
        case 1:
            StoryTitle("Ennyi számszerű jegy érkezett ebben a hónapban")
            StoryCount(value: recap.numericCount)
            StoryText("A havi súlyozott átlagod")
            Text(recapNumber(recap.average)).font(.system(size: 45, weight: .bold))
            if let a = recap.average, let p = recap.previousAverage {
                StoryText("Előző hónap: \(recapNumber(p)) · eltérés: \(Fmt.signed(a - p))")
            }
            if recap.numericCount == 0 { StoryText("Erre a hónapra még nincs mentett, súlyozható számszerű jegy.") }
        case 2:
            StoryTitle(recap.improved != nil ? "Itt léptél előre." : "A hónap egyik erőssége")
            Spacer().frame(height: 24)
            Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 72))
            StoryTitle(recap.improved ?? recap.strongest ?? "Minden kis lépés számít.")
            if let imp = recap.improvement { StoryText("+\(recapNumber(imp)) a tantárgy havi átlagában az előző hónaphoz képest.") }
            if recap.improved == nil && recap.strongest != nil { StoryText("Ebben a tantárgyban volt a legmagasabb havi súlyozott átlagod.") }
            StoryText("Egy nehezebb hónap sem határozza meg, mire vagy képes.")
        case 3:
            StoryTitle("Így álltak össze a jegyeid")
            Spacer().frame(height: 28)
            ForEach([5, 4, 3, 2, 1], id: \.self) { grade in
                let count = recap.distribution[grade] ?? 0
                HStack(spacing: 0) {
                    Text("\(grade)").m3(.titleLarge).frame(width: 28, alignment: .leading)
                    M3Progress(value: recap.numericCount == 0 ? 0 : Double(count) / Double(recap.numericCount), color: fg, track: fg.opacity(0.15), height: 12)
                    Text("\(count)").m3(.bodyLarge).frame(width: 36, alignment: .trailing)
                }.padding(.vertical, 7)
            }
            StoryText("\(recap.activeDays) különböző napon szerepel értékelés a havi adataidban.")
        case 4:
            StoryTitle("Ezek a határidők kísérték a hónapodat")
            StoryCount(value: recap.homework + recap.exams)
            StoryText("\(recap.homework) házi feladat · \(recap.exams) bejelentett dolgozat")
            StoryText("A mentett határidők száma, nem a beadott vagy teljesített feladatoké.")
        case 5:
            StoryTitle("Egy pillantás a jelenléti adatokra")
            StoryCount(value: recap.absenceCount)
            StoryText("mentett hiányzási bejegyzés")
            StoryText("\(recap.lateMinutes) perc mentett késés")
            StoryText("Ez nem teljes jelenléti arány: csak a KRÉTA-ból mentett hiányzásokat és késéseket összesíti.")
        case 6:
            StoryTitle("A saját terveidből")
            StoryCount(value: recap.completed)
            StoryText("erre a hónapra tervezett tételt jelöltél készre")
            Image(systemName: "checkmark.circle").font(.system(size: 64)).padding(24)
            StoryText(recap.completed > 0 ? "Az apró lépések is számítanak. Jó, hogy időt szántál rájuk." : "A következő apró lépést bármikor megtervezheted.")
        default:
            Image(systemName: "heart").font(.system(size: 72))
            StoryTitle(ongoing ? "A történeted még folytatódik." : "Ez volt a hónapod.")
            StoryText("Bármikor visszanézheted. Jövő hónapban új történet vár.\nA saját ritmusodban. Grafit.")
            Button { share = true } label: {
                Text("Megosztható kártya").m3(.labelLarge).frame(maxWidth: .infinity, minHeight: 44).foregroundColor(bg).background(Capsule().fill(fg))
            }.buttonStyle(.plain).padding(.top, 24)
            TextLink(text: "Vissza az eszközökhöz", color: fg, action: onDismiss)
        }
    }
}

private struct StoryTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.headlineMedium, .bold).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 12) }
}
private struct StoryText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.bodyLarge).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 10) }
}
private struct StoryCount: View {
    let value: Int
    @State private var shown: Double = 0
    var body: some View {
        CountingText(value: shown).font(.system(size: 57, weight: .black)).padding(.vertical, 18)
            .onAppear { withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.1)) { shown = Double(value) } }
    }
}
private struct CountingText: View, Animatable {
    var value: Double
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View { Text("\(Int(value.rounded()))") }
}

private struct StoryDecorations: View {
    let phase: Double
    let page: Int
    let color: Color
    var body: some View {
        Canvas { ctx, size in
            let angle = phase * .pi * 2
            for index in 0..<12 {
                let i = Double(index)
                let x = size.width * (i * 0.271 + 0.12).truncatingRemainder(dividingBy: 1)
                let y = size.height * (i * 0.177 + 0.08).truncatingRemainder(dividingBy: 1) + sin(angle + i) * 12
                let opacity = page == 0 || page == 7 ? 0.2 : 0.08
                var c = ctx
                c.translateBy(x: x, y: y); c.rotate(by: .degrees(i * 27 + sin(angle) * 9))
                if index % 3 == 0 {
                    c.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: 32, height: 42), cornerRadius: 6),
                           with: .linearGradient(Gradient(colors: [Color(hex: 0xCE8EEE).opacity(opacity * 2), Color(hex: 0x7753C6).opacity(opacity)]),
                                                 startPoint: .zero, endPoint: CGPoint(x: 32, y: 42)))
                    var line = Path(); line.move(to: CGPoint(x: 8, y: 8)); line.addLine(to: CGPoint(x: 8, y: 34))
                    c.stroke(line, with: .color(color.opacity(opacity)), lineWidth: 2)
                } else if index % 3 == 1 {
                    var plus = Path(); plus.move(to: CGPoint(x: -5, y: 0)); plus.addLine(to: CGPoint(x: 5, y: 0))
                    plus.move(to: CGPoint(x: 0, y: -5)); plus.addLine(to: CGPoint(x: 0, y: 5))
                    c.stroke(plus, with: .color(color.opacity(opacity)), lineWidth: 2)
                } else {
                    c.fill(Path(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8)), with: .color(color.opacity(opacity)))
                }
            }
        }
    }
}

// MARK: Share card

private struct RecapShareSheet: View {
    let recap: MonthlyRecap
    let onDismiss: () -> Void
    @State private var grades = false
    @State private var attendance = false
    @State private var plans = true
    @State private var image: UIImage?

    var body: some View {
        NavigationView {
            Form {
                Section(footer: Text("A kártyán nincs név, iskola vagy fiókazonosító. Csak a kiválasztott adatok kerülnek rá.")) {
                    Toggle("Jegyek és átlag", isOn: $grades)
                    Toggle("Hiányzások és késések", isOn: $attendance)
                    Toggle("Saját tervek", isOn: $plans)
                }
                Section {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 280).frame(maxWidth: .infinity)
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("Grafit havi összefoglaló", image: Image(uiImage: image))) {
                            Label("Kártya megosztása", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("Te választod, mit osztasz meg")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Mégse", action: onDismiss) } }
        }
        .onAppear(perform: render)
        .onChange(of: grades) { _ in render() }
        .onChange(of: attendance) { _ in render() }
        .onChange(of: plans) { _ in render() }
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: RecapCard(recap: recap, grades: grades, attendance: attendance, plans: plans))
        renderer.scale = 1
        image = renderer.uiImage
    }
}

/// 1080×1350 card, same lines as Android's createRecapCard.
private struct RecapCard: View {
    let recap: MonthlyRecap
    let grades: Bool, attendance: Bool, plans: Bool
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(red: 24 / 255, green: 22 / 255, blue: 30 / 255)
            Group {
                line("grafit", 150, 58)
                line("A hónapom", 320, 86)
                line(monthName(recap.month), 400, 40)
                let rows = [grades ? ("\(recap.numericCount) jegy · \(recapNumber(recap.average)) átlag", 50.0) : nil,
                            attendance ? ("\(recap.absenceCount) hiányzás · \(recap.lateMinutes) perc késés", 42.0) : nil,
                            plans ? ("\(recap.completed) készre jelölt saját terv", 46.0) : nil].compactMap { $0 }
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in line(row.0, 580 + Double(i) * 120, row.1) }
                line("A saját ritmusomban.", 1160, 42)
                line("Mentett adatok alapján · grafit.kodiweb.hu", 1250, 26)
            }
        }
        .frame(width: 1080, height: 1350)
    }
    /// Text placed by its baseline, like Canvas.drawText.
    private func line(_ text: String, _ baseline: Double, _ size: Double) -> some View {
        Text(text).font(.system(size: size, weight: .bold)).foregroundColor(.white)
            .alignmentGuide(.top) { d in d[.firstTextBaseline] - baseline }
            .alignmentGuide(.leading) { _ in -88 }
    }
}
