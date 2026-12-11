import SwiftUI

enum Page: Int, CaseIterable, Identifiable {
    case home, timetable, grades, absences
    var id: Int { rawValue }
    var title: String { ["Kezdőlap", "Órarend", "Jegyek", "Hiányzások"][rawValue] }
    var icon: String { ["house", "calendar", "graduationcap", "calendar.badge.exclamationmark"][rawValue] }
}

/// Screen state of `AppContent` (the Android rememberSaveable flags).
final class Nav: ObservableObject {
    @Published var page: Page = .home
    @Published var settings = false
    @Published var settingsPage: SettingsPage?
    @Published var tools = false
    @Published var tool: String?
    @Published var simulator = false
    @Published var simulatorSubject: String?
    @Published var subject: String?
    @Published var login = false
    @Published var profileMenu = false
    /// Room search handed to the room finder from a lesson.
    @Published var room: String?

    var inSubScreen: Bool { settings || tools || simulator || subject != nil }

    func back() {
        if settings, let p = settingsPage, [.cards, .advanced, .subjectColors].contains(p) { settingsPage = .appearance }
        else if settings && settingsPage != nil { settingsPage = nil }
        else if settings { settings = false }
        else if login { login = false }
        else if simulator { simulator = false }
        else if subject != nil { subject = nil }
        else if tools && tool != nil { tool = nil }
        else if tools { tools = false }
        else { page = .home }
    }

    func openTool(_ name: String?) { simulator = false; subject = nil; settings = false; tool = name; tools = true }
}

/// Theme, overlays and the update prompt around the app content (GrafitApp).
struct GrafitRoot: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var dialogs = DialogCenter()
    @StateObject private var nav = Nav()

    var body: some View {
        let a = model.appearance
        let palette = Palette.make(a, systemDark: systemScheme == .dark)
        let theme = Theme(palette: palette, appearance: a, tokens: ThemeCss.tokens(a.customCss))
        ZStack {
            palette.background.ignoresSafeArea()
            AppContent()
            if a.christmas && a.snow && !reduceMotion { Snowfall(dark: palette.dark).allowsHitTesting(false).ignoresSafeArea() }
            Confetti(burst: model.celebrationBurst).allowsHitTesting(false).ignoresSafeArea()
            DialogHost()
            UpdatePrompt()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.theme, theme)
        .environmentObject(dialogs)
        .environmentObject(nav)
        .foregroundColor(palette.onSurface)
        .tint(palette.primary)
        .preferredColorScheme(a.mode == "dark" ? .dark : a.mode == "light" ? .light : nil)
        .onChange(of: model.pendingTool) { tool in
            guard let tool, model.active else { return }
            nav.openTool(tool); model.pendingTool = nil
        }
        .onAppear { if let tool = model.pendingTool, model.active { nav.openTool(tool); model.pendingTool = nil } }
    }
}

struct AppContent: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var floatingHeight: CGFloat = 72
    @StateObject private var detail = DetailHostState()

    private var visiblePages: [Page] {
        Page.allCases.filter { ($0 != .grades || model.appearance.showGrades) && ($0 != .absences || model.appearance.showAbsences) }
    }

    private var route: String {
        if !model.active { return "welcome" }
        if nav.settings { return "settings" }
        if nav.simulator { return "simulator" }
        if nav.subject != nil { return "subject" }
        if nav.tools { return "tools" }
        return "content"
    }

    private var title: String {
        if nav.settings { return nav.settingsPage?.title ?? "Beállítások" }
        if nav.simulator { return "Mi lenne, ha?" }
        if nav.subject != nil { return "Tantárgy" }
        if nav.tools { return nav.tool.map(toolTitle) ?? "Eszközök" }
        return "grafit"
    }

    var body: some View {
        let p = theme.palette
        let showNavigation = model.active && !nav.inSubScreen
        let floating = showNavigation && model.appearance.pillNavigation
        let bottomInset: CGFloat = floating ? floatingHeight + 24 : 0
        DetailHost(state: detail) {
            VStack(spacing: 0) {
                if model.active { TopBar(title: title) }
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        if let error = model.error { ErrorBanner(error: error) }
                        ZStack {
                            switch route {
                            case "welcome": WelcomeScreen().transition(.firkaScreen)
                            case "settings": SettingsScreen().transition(.firkaScreen)
                            case "simulator": SimulatorScreen(initialSubject: nav.simulatorSubject).transition(.firkaScreen)
                            case "subject": SubjectScreen(subject: nav.subject ?? "").transition(.firkaScreen)
                            case "tools": ToolsScreen().transition(.firkaScreen)
                            default:
                                VStack(spacing: 0) {
                                    if model.demo {
                                        Text("Bemutató mód · mintaadatok").m3(.labelMedium)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.horizontal, 20).padding(.vertical, 8)
                                            .background(p.secondaryContainer)
                                    }
                                    TabView(selection: Binding(get: { nav.page }, set: { select($0) })) {
                                        ForEach(visiblePages) { page in
                                            Group {
                                                switch page {
                                                case .home: HomeScreen(bottomInset: bottomInset)
                                                case .timetable: TimetableScreen(bottomInset: bottomInset)
                                                case .grades: GradesScreen(bottomInset: bottomInset)
                                                case .absences: AbsencesScreen(bottomInset: bottomInset)
                                                }
                                            }.tag(page)
                                        }
                                    }
                                    .tabViewStyle(.page(indexDisplayMode: .never))
                                }.transition(.firkaScreen)
                            }
                        }
                        .animation(.timingCurve(0, 0, 0.58, 1, duration: 0.3), value: route)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if model.busy { IndeterminateBar() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    if floating {
                        FloatingNavigation(pages: visiblePages, selected: nav.page, labels: model.appearance.navigationLabels) { select($0) }
                            .frame(maxWidth: 480)
                            .background(GeometryReader { g in Color.clear.onAppear { floatingHeight = g.size.height }
                                .onChange(of: g.size.height) { floatingHeight = $0 } })
                            .padding(.horizontal, 24).padding(.vertical, 12)
                    }
                }
                if showNavigation && !model.appearance.pillNavigation {
                    NavigationBarM3(pages: visiblePages, selected: nav.page, labels: model.appearance.navigationLabels) { select($0) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(isPresented: Binding(get: { nav.profileMenu && model.active }, set: { nav.profileMenu = $0 })) {
            ProfileMenu().environment(\.theme, theme).environmentObject(model).environmentObject(nav).environmentObject(dialogs)
        }
        .fullScreenCover(isPresented: $nav.login) {
            LoginView(onCode: { code, verifier in nav.login = false; model.login(code: code, verifier: verifier) },
                      onCancel: { nav.login = false })
        }
        .onChange(of: model.active) { if $0 { nav.login = false } }
        .onChange(of: model.appearance) { a in
            if (nav.page == .grades && !a.showGrades) || (nav.page == .absences && !a.showAbsences) { nav.page = .home }
        }
    }

    private func select(_ page: Page) {
        if model.appearance.haptics && page != nav.page { Haptics.tab() }
        withAnimation(.timingCurve(0.42, 0, 0.58, 1, duration: 0.175)) { nav.page = page }
    }
}

extension AnyTransition {
    /// Firka's screen change: fade + 4 % vertical slide.
    static var firkaScreen: AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .offset(y: 28)), removal: .opacity.combined(with: .offset(y: 28)))
    }
}

@MainActor
func openLogin(_ model: AppModel, _ nav: Nav) {
    guard !nav.login, !model.profileBusy else { return }
    nav.login = true
}

// MARK: Top bar

struct TopBar: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    let title: String

    var body: some View {
        let p = theme.palette
        let pill = model.appearance.pillToolbar
        let row = HStack(spacing: 0) {
            if nav.inSubScreen {
                IconButtonM3(icon: "arrow.left", label: "Vissza", tint: p.onSurface) { nav.back() }
            } else { Spacer().frame(width: 16) }
            Text(title).m3(.titleLarge, .semibold).foregroundColor(p.onSurface).lineLimit(1)
            if title == "grafit" && model.appearance.christmas {
                Image(systemName: "snowflake").font(.system(size: 18)).foregroundColor(p.primary).padding(.leading, 8)
            }
            Spacer()
            if model.active && !nav.settings { ProfileBubble(expanded: nav.profileMenu) { nav.profileMenu = true } }
        }.frame(height: 64)
        if pill {
            row.background(Capsule().fill(p.surfaceContainer).shadow(color: .black.opacity(0.12), radius: 2, y: 1))
                .padding(.horizontal, 12).padding(.vertical, 8)
        } else {
            row.background(p.surface.ignoresSafeArea(edges: .top))
        }
    }
}

struct ProfileBubble: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    let expanded: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ProfileAvatar(profile: model.profile, name: model.displayName, size: 40)
                .overlay(Circle().stroke(theme.palette.surface, lineWidth: 2))
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                .frame(width: 48, height: 48)
        }
        .buttonStyle(.plain)
        .scaleEffect(expanded ? 0.9 : 1).rotationEffect(.degrees(expanded ? -8 : 0))
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: expanded)
        .padding(.trailing, 8)
        .accessibilityLabel("Profil megnyitása")
    }
}

// MARK: Error banner

struct ErrorBanner: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    let error: String
    var body: some View {
        let p = theme.palette
        VStack(alignment: .leading, spacing: 4) {
            Text(error).m3(.bodyMedium).foregroundColor(p.onErrorContainer)
            FlowLayout(spacing: 0) {
                if model.active { TextLink(text: "Újrapróbálás", enabled: !model.busy) { model.reload() } }
                if model.signedIn && model.authenticationRequired {
                    TextLink(text: "Bejelentkezés újra", enabled: !model.profileBusy) { openLogin(model, nav) }
                }
                TextLink(text: "Bezárás") { model.dismissError() }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(p.errorContainer)
    }
}

// MARK: Navigation bars

/// Material 3 NavigationBar: pill indicator behind the selected icon.
struct NavigationBarM3: View {
    @Environment(\.theme) private var theme
    let pages: [Page]
    let selected: Page
    let labels: Bool
    let select: (Page) -> Void
    var body: some View {
        let p = theme.palette
        HStack(spacing: 8) {
            ForEach(pages) { page in
                let on = page == selected
                Button { select(page) } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            Capsule().fill(on ? p.secondaryContainer : .clear).frame(width: 64, height: 32)
                            Image(systemName: on ? page.icon + (page == .home ? ".fill" : "") : page.icon).font(.system(size: 20))
                                .foregroundColor(on ? p.onSecondaryContainer : p.onSurfaceVariant)
                        }
                        if labels || on {
                            Text(page.title).m3(.labelMedium, on ? .semibold : .medium).lineLimit(1)
                                .foregroundColor(on ? p.onSurface : p.onSurfaceVariant)
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.top, 12).padding(.bottom, 16).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(page.title).accessibilityAddTraits(on ? [.isSelected] : [])
                .animation(.easeOut(duration: 0.2), value: on)
            }
        }
        .padding(.horizontal, 8)
        .background(p.surfaceContainerLow.ignoresSafeArea(edges: .bottom))
    }
}

/// Floating pill navigation with one sliding indicator.
struct FloatingNavigation: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduce
    let pages: [Page]
    let selected: Page
    let labels: Bool
    let select: (Page) -> Void
    var body: some View {
        let p = theme.palette
        let index = pages.firstIndex(of: selected) ?? -1
        GeometryReader { g in
            let count = CGFloat(max(pages.count, 1))
            let spacing: CGFloat = 4
            let item = max(0, (g.size.width - spacing * (count - 1)) / count)
            ZStack(alignment: .leading) {
                if index >= 0 {
                    Capsule().fill(p.primaryContainer).frame(width: item)
                        .offset(x: (item + spacing) * CGFloat(index))
                        .animation(reduce ? nil : .spring(response: 0.4, dampingFraction: 0.78), value: index)
                }
                HStack(spacing: spacing) {
                    ForEach(pages) { page in
                        let on = page == selected
                        Button { select(page) } label: {
                            VStack(spacing: 2) {
                                Image(systemName: page.icon).font(.system(size: 20))
                                if labels || on { Text(page.title).m3(.labelSmall).lineLimit(1) }
                            }
                            .foregroundColor(on ? p.onPrimaryContainer : p.onSurfaceVariant)
                            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Capsule())
                        }.buttonStyle(.plain).accessibilityLabel(page.title)
                    }
                }
            }
        }
        .frame(height: labels ? 56 : 48)
        .padding(6)
        .background(Capsule().fill(p.surfaceContainer).shadow(color: .black.opacity(0.22), radius: 10, y: 4))
        .overlay(Capsule().stroke(p.outlineVariant.opacity(0.4), lineWidth: 1))
    }
}

// MARK: Welcome

struct WelcomeScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme

    var body: some View {
        let p = theme.palette
        let connecting = model.busy || model.profileBusy
        GeometryReader { g in
            let compact = g.size.height < 680
            let spacing: CGFloat = compact ? 16 : 24
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 12) {
                            Image("GrafitIcon").resizable().frame(width: compact ? 40 : 48, height: compact ? 40 : 48)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                .accessibilityLabel("Grafit alkalmazásikon")
                            Text("grafit").m3(.headlineSmall, .semibold)
                        }
                        Spacer().frame(height: spacing)
                        WelcomeIllustration(compact: compact)
                        Spacer().frame(height: spacing)
                        Text("Az iskolád.\nA te ritmusod.").m3(compact ? .headlineLarge : .displaySmall, .bold)
                        Spacer().frame(height: 10)
                        Text("Órarend, jegyek és fontos határidők. Minden egy helyen, a saját stílusodban.")
                            .m3(.bodyLarge).foregroundColor(p.onSurfaceVariant)
                        Spacer().frame(height: 28)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 14) {
                        Button { openLogin(model, nav) } label: {
                            HStack(spacing: 10) {
                                Text(connecting ? "Kapcsolódás…" : "Bejelentkezés KRÉTA-fiókkal").m3(.titleSmall)
                                    .frame(maxWidth: .infinity)
                                if connecting { ProgressView().tint(p.onPrimary).frame(width: 20, height: 20) }
                                else { Image(systemName: "arrow.right").font(.system(size: 18)) }
                            }
                            .padding(.horizontal, 22).padding(.vertical, 16).frame(minHeight: 60)
                            .foregroundColor(p.onPrimary).background(Capsule().fill(p.primary))
                        }.buttonStyle(PressScale()).disabled(connecting).opacity(connecting ? 0.6 : 1)
                        HStack(spacing: 10) {
                            Image(systemName: "lock").font(.system(size: 16)).foregroundColor(p.onSurfaceVariant)
                            Text("A KRÉTA saját oldalán lépsz be. A jelszavadat a Grafit nem tárolja.")
                                .m3(.bodySmall).foregroundColor(p.onSurfaceVariant)
                        }
                        if !model.savedAccounts.isEmpty {
                            Text("Mentett fiókjaid").m3(.labelLarge).foregroundColor(p.onSurfaceVariant).padding(.top, 8)
                            ForEach(model.savedAccounts, id: \.key) { account in
                                Button { model.switchAccount(account.key) } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "person").font(.system(size: 18))
                                        Text("Belépés mentett fiókkal: \(account.name)").m3(.labelLarge).lineLimit(2)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        Image(systemName: "arrow.right").font(.system(size: 16))
                                    }
                                    .padding(.horizontal, 18).padding(.vertical, 12).frame(minHeight: 56)
                                    .foregroundColor(p.primary).overlay(Capsule().stroke(p.outline, lineWidth: 1)).contentShape(Capsule())
                                }.buttonStyle(.plain).disabled(model.busy || model.profileBusy)
                            }
                        }
                        #if DEBUG
                        // Debug builds only (Android exposes demo mode to its UI tests only).
                        Button { model.startDemo() } label: {
                            Text("Bemutató mintaadatokkal").m3(.labelLarge).foregroundColor(p.primary).frame(maxWidth: .infinity, minHeight: 40)
                        }.buttonStyle(.plain).disabled(connecting)
                        #endif
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, spacing)
                .frame(maxWidth: 520).frame(minHeight: g.size.height)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct WelcomeIllustration: View {
    @Environment(\.theme) private var theme
    let compact: Bool
    var body: some View {
        let p = theme.palette
        GeometryReader { g in
            ZStack {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "calendar").font(.system(size: 20)).foregroundColor(p.primary)
                        Text("Órarend").m3(.titleSmall).lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        ForEach(0..<4) { i in
                            RoundedRectangle(cornerRadius: 6).fill(i == 1 ? p.primary : p.primary.opacity(0.13)).frame(height: compact ? 18 : 26)
                        }
                    }
                }
                .padding(compact ? 12 : 18)
                .frame(width: g.size.width * 0.7, height: compact ? 96 : 128, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(p.surfaceContainerHigh).shadow(color: .black.opacity(0.16), radius: 6, y: 3))
                .rotationEffect(.degrees(-5))
                .position(x: 10 + g.size.width * 0.35, y: g.size.height / 2)
                VStack(spacing: 8) {
                    Image(systemName: "graduationcap").font(.system(size: compact ? 24 : 30))
                    Text("Jegyek").m3(.titleSmall).lineLimit(1)
                }
                .foregroundColor(p.onSecondaryContainer)
                .frame(width: g.size.width * 0.45, height: compact ? 84 : 112)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(p.secondaryContainer).shadow(color: .black.opacity(0.2), radius: 8, y: 4))
                .rotationEffect(.degrees(7))
                .position(x: g.size.width - 10 - g.size.width * 0.225, y: g.size.height / 2 + 12)
            }
        }
        .frame(height: compact ? 140 : 188)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous)
            .fill(LinearGradient(colors: [p.primaryContainer.opacity(0.35), p.tertiaryContainer.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .accessibilityElement().accessibilityLabel("Órarend, jegyek és határidők egy helyen")
    }
}

// MARK: Celebrations and Christmas

/// A short confetti burst (110 pieces, 2.4 s, air drag and gravity), drawn in one Canvas.
struct Confetti: View {
    @Environment(\.theme) private var theme
    let burst: Int
    @State private var start: Date?

    var body: some View {
        Group {
            if burst > 0, let start {
                TimelineView(.animation) { timeline in
                    let progress = min(1, timeline.date.timeIntervalSince(start) / 2.4)
                    Canvas { ctx, size in
                        guard progress < 1 else { return }
                        let p = theme.palette
                        let colors: [Color] = [p.primary, p.tertiary, p.secondary, Color(hex: 0x216B4A), Color(hex: 0xF2B705), Color(hex: 0xE5547A)]
                        var rng = SeededRandom(seed: UInt64(burst) &* 7919)
                        let t = progress * 2.4
                        let origin = CGPoint(x: size.width / 2, y: size.height * 0.32)
                        let gravity = 1500.0
                        let fade = min(max((1 - progress) / 0.25, 0), 1)
                        for _ in 0..<110 {
                            let angle = (-90 + (rng.next() - 0.5) * 150) * .pi / 180
                            let speed = 520 + rng.next() * 900, side = 5 + rng.next() * 6, spin = rng.next() * 360
                            let turn = (rng.next() - 0.5) * 900
                            let color = colors[Int(rng.next() * Double(colors.count)) % colors.count]
                            let round = rng.next() < 0.25, drift = (rng.next() - 0.5) * 60
                            let travel = speed * (1 - exp(-2.2 * t)) / 2.2
                            let x = origin.x + cos(angle) * travel + sin(t * 3 + spin) * drift
                            let y = origin.y + sin(angle) * travel + 0.5 * gravity * t * t * 0.35
                            if y > size.height + 40 { continue }
                            if round {
                                ctx.fill(Path(ellipseIn: CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)), with: .color(color.opacity(fade)))
                            } else {
                                var c = ctx
                                c.translateBy(x: x, y: y); c.rotate(by: .degrees(spin + turn * t))
                                c.fill(Path(CGRect(x: -side / 2, y: -side / 4, width: side, height: side / 2)), with: .color(color.opacity(fade)))
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: burst) { _ in start = Date() }
        .accessibilityHidden(true)
    }
}

struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 1_000_000) / 1_000_000
    }
}

struct Snowfall: View {
    let dark: Bool
    private let flakes: [(x: Double, y: Double, r: Double, speed: Double, sway: Double, phase: Double, alpha: Double)] = {
        var rng = SeededRandom(seed: 1225)
        return (0..<48).map { _ in (rng.next(), rng.next(), 1.5 + rng.next() * 2.5, 0.6 + rng.next() * 0.8, 6 + rng.next() * 14, rng.next() * 2 * .pi, 0.45 + rng.next() * 0.45) }
    }()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 24) / 24
            Canvas { ctx, size in
                let color = dark ? Color.white : Color(hex: 0x9FB4C7)
                for f in flakes {
                    let progress = (f.y + time * f.speed * 2).truncatingRemainder(dividingBy: 1)
                    let x = f.x * size.width + sin(progress * 4 * .pi + f.phase) * f.sway
                    ctx.fill(Path(ellipseIn: CGRect(x: x - f.r, y: progress * size.height - f.r, width: f.r * 2, height: f.r * 2)), with: .color(color.opacity(f.alpha)))
                }
            }
        }.accessibilityHidden(true)
    }
}

struct ChristmasBanner: View {
    @Environment(\.theme) private var theme
    let today: Day
    var body: some View {
        let p = theme.palette
        let days = today.days(until: Day(year: today.year, month: 12, day: 24))
        let text = today.month == 12 && (24...26).contains(today.day) ? "Boldog karácsonyt!" : (1...60).contains(days) ? "Még \(days) nap karácsonyig" : "Kellemes ünnepeket!"
        HStack(spacing: 12) {
            Image(systemName: "snowflake").foregroundColor(p.onSecondaryContainer)
            Text(text).m3(.titleSmall, .semibold).foregroundColor(p.onSecondaryContainer)
            Spacer()
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(theme.large.fill(p.secondaryContainer))
    }
}
