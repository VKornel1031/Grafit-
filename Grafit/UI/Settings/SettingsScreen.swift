import SwiftUI
import UserNotifications

enum SettingsPage: String, CaseIterable, Identifiable {
    case appearance, cards, advanced, subjectColors, homeAndNavigation, notifications, liveLesson, privacy, motion, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .appearance: return "Megjelenés"
        case .cards: return "Kártyák és betűk"
        case .advanced: return "Saját színek és CSS"
        case .subjectColors: return "Tantárgyszínek"
        case .homeAndNavigation: return "Kezdőlap és navigáció"
        case .notifications: return "Értesítések"
        case .liveLesson: return "Élő tanóra"
        case .privacy: return "Adatvédelem"
        case .motion: return "Mozgás és teljesítmény"
        case .about: return "A Grafitról"
        }
    }
    var icon: String {
        switch self {
        case .appearance, .subjectColors: return "paintpalette"
        case .cards: return "textformat.size"
        case .advanced: return "eyedropper"
        case .homeAndNavigation: return "rectangle.3.group"
        case .notifications: return "bell"
        case .liveLesson: return "timer"
        case .privacy: return "eye.slash"
        case .motion: return "speedometer"
        case .about: return "info.circle"
        }
    }
    var keywords: String {
        switch self {
        case .appearance: return "téma sötét világos material you szín kiemelőszín pill sáv fekete karácsony hóesés ünnep"
        case .cards: return "kártya lekerekítés kompakt betű betűméret talpas monospace"
        case .advanced: return "css jegyszín színszerep egyéni visszaállítás"
        case .subjectColors: return "tantárgy szín színek órarend jelölés"
        case .homeAndNavigation: return "kezdőlap összesítő jegyek teendők órarend alsó sáv hiányzások"
        case .notifications: return "értesítés jegy házi dolgozat gyengébb szöveg próba"
        case .liveLesson: return "élő tanóra visszaszámlálás állapotsáv live activity dynamic island"
        case .privacy: return "jegyek elrejtése rejtés"
        case .motion: return "120 hz 60 hz képfrissítés rezgés animáció konfetti ünneplés ötös"
        case .about: return "frissítés verzió licenc github névjegy"
        }
    }
    var inHub: Bool { ![.cards, .advanced, .subjectColors].contains(self) }
    var depth: Int { [.cards, .advanced, .subjectColors].contains(self) ? 2 : 1 }
}

struct SettingsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var forward = true

    var body: some View {
        ZStack {
            Group {
                switch nav.settingsPage {
                case nil: SettingsHub()
                case .about?: AboutScreen()
                case let page?:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            switch page {
                            case .appearance: AppearanceSettings()
                            case .cards: CardAndTextSettings()
                            case .advanced: AppearanceOptions()
                            case .subjectColors: SubjectColorSettings()
                            case .homeAndNavigation: HomeNavigationSettings()
                            case .notifications: NotificationSettings()
                            case .liveLesson: LiveLessonSettings()
                            case .privacy:
                                SettingsGroup {
                                    SettingToggle(title: "Jegyek elrejtése", checked: model.appearance.hideGrades, subtitle: "Érintsd meg a jegyet a felfedéshez") {
                                        var a = model.appearance; a.hideGrades = $0; model.customize(a)
                                    }
                                }
                            case .motion: MotionSettings()
                            case .about: EmptyView()
                            }
                            Spacer().frame(height: 24)
                        }.padding(16)
                    }
                }
            }
            .id(nav.settingsPage?.rawValue ?? "hub")
            .transition(reduce ? .identity : .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                                         removal: .opacity))
        }
        .animation(reduce ? nil : .timingCurve(0, 0, 0.58, 1, duration: 0.32), value: nav.settingsPage)
        .onChange(of: nav.settingsPage) { [old = nav.settingsPage] new in forward = (new?.depth ?? 0) >= (old?.depth ?? 0) }
    }
}

private struct SettingsHub: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    @State private var query = ""

    private func subtitle(_ page: SettingsPage) -> String {
        let a = model.appearance
        switch page {
        case .appearance: return a.christmas ? "Karácsonyi mód bekapcsolva" : "Téma, színek, alsó sáv"
        case .cards: return "Kártyastílus, lekerekítés, betűk"
        case .advanced: return "Jegyszínek, színszerepek, CSS-téma"
        case .subjectColors: return a.subjectColors ? "Bekapcsolva" : "Kikapcsolva"
        case .homeAndNavigation: return "Mi látszik a kezdőlapon és a sávban"
        case .notifications: return model.notificationOptions.enabled ? "Bekapcsolva" : "Kikapcsolva"
        case .liveLesson: return model.notificationOptions.liveLesson ? "Visszaszámlálás bekapcsolva" : "Kikapcsolva"
        case .privacy: return a.hideGrades ? "Jegyek elrejtve" : "Jegyek láthatók"
        case .motion: return "ProMotion · rezgés \(a.haptics ? "be" : "ki")"
        case .about: return "\(model.updates.version) · frissítések, licenc"
        }
    }

    var body: some View {
        let c = theme.palette
        let term = query.trimmingCharacters(in: .whitespaces).lowercased()
        let pages = SettingsPage.allCases.filter { term.isEmpty ? $0.inHub : $0.title.lowercased().contains(term) || $0.keywords.contains(term) }
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(c.onSurfaceVariant)
                    TextField("Beállítás keresése", text: Binding(get: { query }, set: { query = String($0.prefix(40)) })).font(.system(size: 16))
                    if !query.isEmpty { IconButtonM3(icon: "xmark", label: "Keresés törlése") { query = "" } }
                }
                .padding(.leading, 16).frame(minHeight: 56).overlay(Capsule().stroke(c.outline, lineWidth: 1))
                if pages.isEmpty {
                    Text("Nincs ilyen beállítás.").m3(.bodyLarge).foregroundColor(c.onSurfaceVariant).padding(8).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    SettingsGroup {
                        ForEach(Array(pages.enumerated()), id: \.element) { i, page in
                            if i > 0 { Divider2(leading: 72) }
                            SettingsLink(title: page.title, subtitle: subtitle(page), icon: page.icon) { nav.settingsPage = page }
                        }
                    }
                }
            }.padding(16)
        }
    }
}

private func cardStyleLabel(_ s: String) -> String { s == "filled" ? "Kitöltött" : s == "elevated" ? "Árnyékos" : "Körvonalas" }

/// A miniature of the app that follows the current settings.
private struct AppearancePreview: View {
    @Environment(\.theme) private var theme
    let a: Appearance
    var body: some View {
        let c = theme.palette
        let corner = RoundedRectangle(cornerRadius: CGFloat(a.radius / 2), style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            Text("ÉLŐ ELŐNÉZET").m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
            VStack(spacing: 8) {
                Group {
                    if a.pillToolbar { Capsule().fill(c.surfaceContainer) } else { Rectangle().fill(c.background) }
                }.frame(height: 22)
                corner.fill(c.primaryContainer).frame(height: 40)
                HStack {
                    corner.fill(c.surfaceContainerLow).overlay(a.cardStyle == "outlined" ? corner.stroke(c.outlineVariant, lineWidth: 1) : nil)
                        .frame(height: 26).frame(maxWidth: .infinity)
                    Spacer().frame(maxWidth: .infinity).frame(width: 60)
                }
                HStack {
                    Capsule().fill(c.primaryContainer).frame(width: 44)
                    ForEach(0..<3, id: \.self) { _ in Spacer(); Circle().fill(c.onSurfaceVariant.opacity(0.6)).frame(width: 12, height: 12) }
                    Spacer()
                }
                .padding(5).frame(height: 36)
                .background(Group { if a.pillNavigation { Capsule().fill(c.surfaceContainer) } else { Rectangle().fill(c.surfaceContainerLow) } })
                .padding(.horizontal, a.pillNavigation ? 24 : 0)
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(c.background))
        }
        .padding(14).background(theme.extraLarge.fill(c.surfaceContainerHigh))
    }
}

private struct AppearanceSettings: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    var body: some View {
        let a = model.appearance
        let c = theme.palette
        AppearancePreview(a: a)
        SettingsLabel("Téma")
        Segmented(options: [("system", "Rendszer"), ("light", "Világos"), ("dark", "Sötét")], selected: a.mode) { m in var x = a; x.mode = m; model.customize(x) }
        SettingsGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text("Kiemelőszín").m3(.bodyMedium).foregroundColor(c.onSurfaceVariant)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(0..<Palette.seeds.count, id: \.self) { index in
                            let selected = a.color == index
                            Button { if !a.christmas { var x = a; x.color = index; x.dynamic = false; model.customize(x) } } label: {
                                ZStack {
                                    Circle().fill(Palette.seeds[index])
                                    if selected { Image(systemName: "checkmark").font(.system(size: 16, weight: .semibold)).foregroundColor(.white) }
                                }
                                .frame(width: 40, height: 40)
                                .overlay(Circle().stroke(selected ? c.onSurface : .clear, lineWidth: 3))
                            }.buttonStyle(.plain).accessibilityLabel(Palette.seedNames[index] + (selected ? " kiválasztva" : ""))
                        }
                    }.padding(2)
                }.opacity(a.christmas ? 0.38 : 1)
                if a.christmas { Text("A karácsonyi mód saját színeket használ.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant) }
            }.padding(.horizontal, 16).padding(.vertical, 8)
        }
        SettingsLabel("Ünnepi")
        SettingsGroup {
            SettingToggle(title: "Karácsonyi mód", checked: a.christmas, subtitle: "Piros-zöld-arany téma és ünnepi üdvözlés") { var x = a; x.christmas = $0; model.customize(x) }
            SettingToggle(title: "Hóesés", checked: a.snow, subtitle: "Finoman hulló hó a képernyőn", enabled: a.christmas) { var x = a; x.snow = $0; model.customize(x) }
        }
        SettingsLabel("Sávok")
        SettingsGroup {
            SettingToggle(title: "Lebegő, pill alakú alsó sáv", checked: a.pillNavigation) { var x = a; x.pillNavigation = $0; model.customize(x) }
            SettingToggle(title: "Pill alakú felső sáv", checked: a.pillToolbar) { var x = a; x.pillToolbar = $0; model.customize(x) }
            SettingToggle(title: "Feliratok mindig látszanak", checked: a.navigationLabels) { var x = a; x.navigationLabels = $0; model.customize(x) }
            SettingToggle(title: "Tiszta fekete sötét mód", checked: a.pureBlack) { var x = a; x.pureBlack = $0; model.customize(x) }
        }
        SettingsGroup {
            SettingsLink(title: "Kártyák és betűk", subtitle: "\(cardStyleLabel(a.cardStyle)) · \(Int(a.radius)) px · \(Int((a.textScale * 100).rounded()))%",
                         icon: SettingsPage.cards.icon) { nav.settingsPage = .cards }
            Divider2(leading: 72)
            SettingsLink(title: "Tantárgyszínek", subtitle: a.subjectColors ? "Színes jelölés az órarendben és a jegyeknél" : "Kikapcsolva",
                         icon: SettingsPage.subjectColors.icon) { nav.settingsPage = .subjectColors }
            Divider2(leading: 72)
            SettingsLink(title: "Haladó: saját színek és CSS", subtitle: "Jegyszínek, színszerepek, CSS-téma", icon: SettingsPage.advanced.icon) { nav.settingsPage = .advanced }
        }
        SettingsHint("A Material You (háttérképből vett színek) Android-funkció, iOS-en a fenti palettát vagy a saját CSS-színeket használhatod.")
    }
}

private struct CardAndTextSettings: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    var body: some View {
        let a = model.appearance
        let c = theme.palette
        AppearancePreview(a: a)
        SettingsLabel("Kártyastílus")
        HStack(spacing: 8) {
            ForEach([("filled", "Kitöltött"), ("outlined", "Körvonalas"), ("elevated", "Árnyékos")], id: \.0) { style in
                ChoiceTile(label: style.1, selected: a.cardStyle == style.0, action: { var x = a; x.cardStyle = style.0; model.customize(x) }) {
                    let shape = RoundedRectangle(cornerRadius: CGFloat(a.radius / 2), style: .continuous)
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(c.primary.opacity(0.7)).frame(height: 6).frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 20)
                        Capsule().fill(c.onSurfaceVariant.opacity(0.4)).frame(height: 6).padding(.trailing, 40)
                    }
                    .padding(8).frame(height: 42).frame(maxWidth: .infinity)
                    .background(shape.fill(style.0 == "filled" ? c.surfaceContainerHighest : c.surfaceContainerLow)
                        .shadow(color: .black.opacity(style.0 == "elevated" ? 0.25 : 0), radius: 4, y: 2))
                    .overlay(style.0 == "outlined" ? shape.stroke(c.outline, lineWidth: 1) : nil)
                    .padding(.horizontal, 6)
                }
            }
        }
        SettingsGroup {
            SettingsSlider(title: "Lekerekítés", valueLabel: "\(Int(a.radius)) px", value: a.radius, range: 0...40, step: 4,
                           start: { Image(systemName: "square").font(.system(size: 16)) }, end: { Image(systemName: "circle").font(.system(size: 16)) }) {
                var x = a; x.radius = $0; model.customize(x)
            }
            SettingToggle(title: "Kompakt kártyák", checked: a.compact, subtitle: "Kevesebb térköz a listákban") { var x = a; x.compact = $0; model.customize(x) }
        }
        SettingsLabel("Betűtípus")
        HStack(spacing: 8) {
            ForEach([("sans", "Letisztult", Font.Design.default), ("serif", "Talpas", .serif), ("mono", "Monospace", .monospaced)], id: \.0) { f in
                ChoiceTile(label: f.1, selected: a.fontFamily == f.0, action: { var x = a; x.fontFamily = f.0; model.customize(x) }) {
                    Text("Aa").font(.system(size: 28, design: f.2)).foregroundColor(c.onSurface)
                }
            }
        }
        SettingsGroup {
            SettingsSlider(title: "Betűméret", valueLabel: "\(Int((a.textScale * 100).rounded()))%", value: a.textScale, range: 0.85...1.3, step: 0.05,
                           start: { Text("A").font(.system(size: 12, weight: .medium)) }, end: { Text("A").font(.system(size: 22)) }) {
                var x = a; x.textScale = $0; model.customize(x)
            }
            SettingsHint("A rendszer betűmérete (Dinamikus szöveg) továbbra is érvényes.").padding(.horizontal, 16).padding(.bottom, 12)
        }
    }
}

private struct HomeNavigationSettings: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let a = model.appearance
        SettingsLabel("Kezdőlap")
        SettingsGroup {
            SettingToggle(title: "Tanulmányi összesítő", checked: a.homeMetrics) { var x = a; x.homeMetrics = $0; model.customize(x) }
            SettingToggle(title: "Legutóbbi jegyek", checked: a.homeGrades) { var x = a; x.homeGrades = $0; model.customize(x) }
            SettingToggle(title: "Teendők és hírek", checked: a.homeTasks) { var x = a; x.homeTasks = $0; model.customize(x) }
            SettingToggle(title: "Mai órarend", checked: a.homeTimetable) { var x = a; x.homeTimetable = $0; model.customize(x) }
        }
        SettingsLabel("Alsó sáv")
        SettingsGroup {
            SettingToggle(title: "Jegyek az alsó sávban", checked: a.showGrades) { var x = a; x.showGrades = $0; model.customize(x) }
            SettingToggle(title: "Hiányzások az alsó sávban", checked: a.showAbsences) { var x = a; x.showAbsences = $0; model.customize(x) }
        }
    }
}

private struct MotionSettings: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let a = model.appearance
        let maxFps = UIScreen.main.maximumFramesPerSecond
        SettingsLabel("Képfrissítés")
        SettingsGroup {
            VStack(alignment: .leading, spacing: 8) {
                Segmented(options: [(60, "60 Hz"), (120, "120 Hz")], selected: maxFps > 60 ? a.refreshRate : 60, enabled: { $0 == 60 || maxFps > 60 }) {
                    var x = a; x.refreshRate = $0; model.customize(x)
                }
                SettingsHint(maxFps > 60 ? "Az iOS ProMotion maga dönti el a képfrissítést; az alkalmazás a 120 Hz-es animációkat engedi, ha a kijelző támogatja. Az Alacsony fogyasztású mód 60 Hz-re korlátoz."
                             : "Ez a kijelző nem kínál 120 Hz-et.")
            }.padding(.horizontal, 16).padding(.vertical, 8)
        }
        SettingsGroup {
            SettingToggle(title: "Rezgés lapváltáskor", checked: a.haptics) { var x = a; x.haptics = $0; model.customize(x) }
            SettingToggle(title: "Ünneplés ötösnél", checked: a.celebrations, subtitle: "Konfetti, amikor új 5-öst kapsz") { var x = a; x.celebrations = $0; model.customize(x) }
        }
    }
}

// MARK: Advanced colours and CSS

private struct AppearanceOptions: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var allColors = false

    var body: some View {
        let a = model.appearance
        let c = theme.palette
        let tokens = ThemeCss.tokens(a.customCss)
        let basic = [("primary", "Elsődleges szín"), ("secondary", "Másodlagos szín"), ("tertiary", "Harmadlagos szín"),
                     ("background", "Háttér"), ("surface", "Felületek"), ("card", "Kártyák háttere")]
        let shown = basic + (allColors ? ThemeCss.colors.filter { n in !basic.contains { $0.0 == n } && !n.hasPrefix("grade-") }.map { ($0, "CSS · \($0)") } : [])
        VStack(alignment: .leading, spacing: 12) {
            SettingsHint("A saját színek felülírják a paletta színeit.")
            SettingsLabel("Színszerepek")
            SettingsGroup {
                ForEach(Array(shown.enumerated()), id: \.offset) { i, role in
                    Button { edit(role.0) } label: {
                        HStack(spacing: 0) {
                            Circle().fill(tokens[role.0].flatMap { Color(css: $0) } ?? roleDefault(role.0)).frame(width: 32, height: 32)
                                .overlay(Circle().stroke(c.outlineVariant, lineWidth: 1))
                            Text(role.1).m3(.bodyLarge).foregroundColor(c.onSurface).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14)
                            Text(tokens[role.0] ?? "Alap").m3(.labelMedium).foregroundColor(c.onSurfaceVariant)
                            Image(systemName: "chevron.right").foregroundColor(c.onSurfaceVariant).padding(.leading, 4)
                        }.padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if i < shown.count - 1 { Divider2(leading: 62) }
                }
                TextLink(text: allColors ? "Kevesebb színszerep" : "Összes színszerep") { allColors.toggle() }.padding(.leading, 8)
            }
            SettingsLabel("Jegyszínek")
            SettingsGroup {
                HStack {
                    ForEach(1...5, id: \.self) { n in
                        let name = "grade-\(n)"
                        let color = tokens[name].flatMap { Color(css: $0) } ?? roleDefault(name)
                        Button { edit(name) } label: {
                            VStack(spacing: 6) {
                                Text("\(n)").m3(.titleMedium, .semibold).foregroundColor(color.contrast).frame(width: 44, height: 44).background(Circle().fill(color))
                                Text(tokens[name] != nil ? "Saját" : "Alap").m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                            }.padding(6).frame(maxWidth: .infinity)
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 12).padding(.vertical, 14)
            }
            SettingsLabel("CSS-téma")
            SettingsGroup {
                SettingsLink(title: "Egyéni CSS-téma szerkesztése", subtitle: "--grafit- változók egy :root blokkban", icon: "chevron.left.forwardslash.chevron.right") {
                    dialogs.show { CssEditorDialog(initial: a.customCss) }
                }
            }
            HStack(spacing: 8) {
                PillButton(text: "Színek visszaállítása", enabled: tokens.keys.contains { ThemeCss.colors.contains($0) }, tonal: true) {
                    dialogs.show {
                        M3Dialog(title: "Saját színek visszaállítása?", confirm: "Színek visszaállítása", onConfirm: {
                            var x = model.appearance; x.customCss = (try? ThemeCss.resetColors(x.customCss)) ?? x.customCss; model.customize(x); dialogs.dismiss()
                        }, onDismiss: { dialogs.dismiss() }) {
                            Text("Az összes saját felületi és jegyszín törlődik a CSS-témából. A kiválasztott paletta színei térnek vissza. Az elrendezés, betűk és egyéb beállítások megmaradnak.").m3(.bodyMedium)
                        }
                    }
                }
                OutlinePillButton(text: "Minden alaphelyzetbe", color: c.error) {
                    dialogs.show {
                        M3Dialog(title: "Megjelenés visszaállítása?", confirm: "Visszaállítás", onConfirm: { model.customize(Appearance()); dialogs.dismiss() }, onDismiss: { dialogs.dismiss() }) {
                            Text("A téma, CSS és elrendezés alapértékekre áll. A profilod és az iskolai adatok megmaradnak.").m3(.bodyMedium)
                        }
                    }
                }
            }
        }
    }

    private func roleDefault(_ role: String) -> Color {
        let c = theme.palette
        switch role {
        case "primary": return c.primary; case "secondary": return c.secondary; case "tertiary": return c.tertiary
        case "background": return c.background; case "surface": return c.surface; case "card": return c.surfaceContainerLow
        case "on-primary": return c.onPrimary; case "primary-container": return c.primaryContainer; case "on-primary-container": return c.onPrimaryContainer
        case "on-secondary": return c.onSecondary; case "secondary-container": return c.secondaryContainer; case "on-secondary-container": return c.onSecondaryContainer
        case "on-tertiary": return c.onTertiary; case "tertiary-container": return c.tertiaryContainer; case "on-tertiary-container": return c.onTertiaryContainer
        case "on-background": return c.onBackground; case "on-surface": return c.onSurface; case "surface-variant": return c.surfaceVariant
        case "on-surface-variant": return c.onSurfaceVariant; case "outline": return c.outline; case "outline-variant": return c.outlineVariant
        case "error": return c.error; case "on-error": return c.onError; case "error-container": return c.errorContainer; case "on-error-container": return c.onErrorContainer
        default:
            if role.hasPrefix("grade-"), let n = Int(role.dropFirst(6)), (1...5).contains(n) { return Color(hex: Theme.gradeDefaults[n - 1]) }
            return c.onSurface
        }
    }

    private func edit(_ role: String) {
        let fallback = roleDefault(role).hexString
        dialogs.show { ColorRoleDialog(role: role, initial: ThemeCss.tokens(model.appearance.customCss)[role] ?? fallback) }
    }
}

private struct ColorRoleDialog: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let role: String
    @State private var value: String
    init(role: String, initial: String) { self.role = role; _value = State(initialValue: initial) }
    var body: some View {
        let validation = Result { try ThemeCss.replace(model.appearance.customCss, role, value) }
        M3Dialog(icon: "paintpalette", title: "Szín · \(role)", confirm: "Alkalmazás", confirmEnabled: (try? validation.get()) != nil, confirmPill: true,
                 onConfirm: { if let css = try? validation.get() { var a = model.appearance; a.customCss = css; model.customize(a) }; dialogs.dismiss() },
                 onDismiss: { dialogs.dismiss() }) {
            ColorWheel(value: value) { value = $0 }
            OutlinedField(label: "Hex szín", text: $value, error: (try? validation.get()) == nil, mono: true, keyboard: .asciiCapable)
            switch validation {
            case .success: theme.medium.fill(Color(css: value) ?? .clear).frame(height: 56)
            case .failure(let e): Text((e as? InvalidData)?.message ?? e.localizedDescription).m3(.bodyMedium).foregroundColor(theme.palette.error)
            }
            TextLink(text: "Eredeti szín visszaállítása") {
                var a = model.appearance; a.customCss = (try? ThemeCss.replace(a.customCss, role, nil)) ?? a.customCss; model.customize(a); dialogs.dismiss()
            }
        }
    }
}

private struct CssEditorDialog: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var draft: String
    init(initial: String) { _draft = State(initialValue: initial) }
    var body: some View {
        let validation = Result { try ThemeCss.parse(draft) }
        let ok = (try? validation.get()) != nil
        M3Dialog(icon: "chevron.left.forwardslash.chevron.right", title: "Egyéni CSS-téma", confirm: "Alkalmazás", confirmEnabled: ok, confirmPill: true,
                 onConfirm: { var a = model.appearance; a.customCss = draft; model.customize(a); dialogs.dismiss() }, onDismiss: { dialogs.dismiss() }) {
            OutlinedField(label: "", text: $draft, lines: 6, error: !ok, mono: true, keyboard: .asciiCapable)
            if case .failure(let e) = validation { Text((e as? InvalidData)?.message ?? e.localizedDescription).m3(.bodyMedium).foregroundColor(theme.palette.error) }
            TextLink(text: "Példa betöltése") { draft = ThemeCss.template }
            Text("Színek: \(ThemeCss.colors.joined(separator: ", ")). Egyéb: radius, font-scale, font-family (sans/serif/mono), toolbar és navigation (pill/standard), card-style (filled/outlined/elevated). Minden név előtt --grafit- áll.").m3(.bodySmall)
        }
    }
}

/// Hue/saturation wheel with brightness, hue and saturation sliders.
struct ColorWheel: View {
    let value: String
    let onChange: (String) -> Void
    @State private var hue: Double = 0
    @State private var saturation: Double = 0
    @State private var brightness: Double = 1
    @State private var loaded = false

    private func hsv(_ c: Color) -> (Double, Double, Double) {
        let (r, g, b, _) = c.rgba
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        var h: Double = 0
        if d != 0 {
            if mx == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = 60 * ((b - r) / d + 2) }
            else { h = 60 * ((r - g) / d + 4) }
        }
        return ((h + 360).truncatingRemainder(dividingBy: 360), mx == 0 ? 0 : d / mx, mx)
    }
    private func emit() { onChange(Color(hue: hue / 360, saturation: saturation, brightness: brightness).hexString) }
    private func load(_ v: String) {
        guard v.range(of: "^#[0-9a-fA-F]{3}([0-9a-fA-F]{3})?$", options: .regularExpression) != nil, let c = Color(css: v) else { return }
        let x = hsv(c); if x.1 > 0 { hue = x.0 }; saturation = x.1; brightness = x.2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                let radius = min(g.size.width, g.size.height) / 2 - 8
                let center = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
                ZStack {
                    Circle().fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, Color(red: 1, green: 0, blue: 1), .red], center: .center))
                        .frame(width: radius * 2, height: radius * 2)
                    Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: radius))
                        .frame(width: radius * 2, height: radius * 2)
                    Circle().fill(Color.black.opacity(1 - brightness)).frame(width: radius * 2, height: radius * 2)
                    let angle = hue * .pi / 180
                    ZStack {
                        Circle().fill(.black).frame(width: 18, height: 18)
                        Circle().fill(.white).frame(width: 14, height: 14)
                        Circle().fill(Color(hue: hue / 360, saturation: saturation, brightness: brightness)).frame(width: 10, height: 10)
                    }.position(x: center.x + cos(angle) * saturation * radius, y: center.y + sin(angle) * saturation * radius)
                }
                .frame(width: g.size.width, height: g.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    let x = v.location.x - center.x, y = v.location.y - center.y
                    hue = (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
                    saturation = min(max(hypot(x, y) / max(radius, 1), 0), 1)
                    if brightness == 0 { brightness = 1 }
                    emit()
                })
            }
            .frame(height: 210)
            .accessibilityLabel("Színkör: árnyalat és telítettség")
            Text("Fényerő · \(Int((brightness * 100).rounded()))%").m3(.labelMedium)
            Slider(value: Binding(get: { brightness }, set: { brightness = $0; emit() }), in: 0...1).accessibilityLabel("Szín fényereje")
            Text("Árnyalat").m3(.labelMedium)
            Slider(value: Binding(get: { hue }, set: { hue = $0; emit() }), in: 0...359.99).accessibilityLabel("Szín árnyalata")
            Text("Telítettség").m3(.labelMedium)
            Slider(value: Binding(get: { saturation }, set: { saturation = $0; emit() }), in: 0...1).accessibilityLabel("Szín telítettsége")
        }
        .onAppear { if !loaded { loaded = true; load(value) } }
        .onChange(of: value) { load($0) }
    }
}

// MARK: Subject colours

private struct SubjectColorSettings: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @State private var open: String?
    var body: some View {
        let a = model.appearance
        let c = theme.palette
        var seen = Set<String>()
        let subjects = ((model.data?.lessons.map(\.subject) ?? []) + (model.data?.grades.map(\.subject) ?? []))
            .filter { !$0.isBlank && seen.insert(Theme.subjectKey($0)).inserted }.sorted { Theme.subjectKey($0) < Theme.subjectKey($1) }
        SettingsGroup {
            SettingToggle(title: "Tantárgyszínek", checked: a.subjectColors, subtitle: "Színes jelölés az órarendben és a jegyeknél") { var x = a; x.subjectColors = $0; model.customize(x) }
        }
        if a.subjectColors {
            if subjects.isEmpty {
                SettingsHint("Az első szinkronizálás után itt jelennek meg a tantárgyaid.")
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ÉLŐ ELŐNÉZET").m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                    ForEach(Array(subjects.prefix(3).enumerated()), id: \.offset) { i, subject in
                        HStack(spacing: 0) {
                            Text("0\(8 + i):00").m3(.labelMedium, .semibold).frame(width: 48, alignment: .leading)
                            Capsule().fill(theme.subjectColor(subject) ?? c.primary).frame(width: 3, height: 28)
                            Text(subject).m3(.bodyMedium, .medium).lineLimit(1).padding(.leading, 12)
                            Spacer()
                        }.padding(10).background(theme.medium.fill(c.background))
                    }
                }.padding(14).background(theme.extraLarge.fill(c.surfaceContainerHigh))
                SettingsLabel("Tantárgyak")
                SettingsGroup {
                    ForEach(Array(subjects.enumerated()), id: \.offset) { i, subject in
                        let selected = Theme.subjectColorIndex(subject, a.subjectColorMap)
                        let custom = a.subjectColorMap[Theme.subjectKey(subject)] != nil
                        let expanded = open == subject
                        Button { withAnimation(.easeOut(duration: 0.2)) { open = expanded ? nil : subject } } label: {
                            HStack(spacing: 0) {
                                Circle().fill(theme.paletteColor(selected)).frame(width: 28, height: 28)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(subject).m3(.bodyLarge).foregroundColor(c.onSurface).lineLimit(1)
                                    Text("\(Theme.subjectPaletteNames[selected]) · \(custom ? "saját" : "automatikus")").m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14)
                                Image(systemName: expanded ? "chevron.up" : "chevron.down").foregroundColor(c.onSurfaceVariant)
                                    .accessibilityLabel(expanded ? "Bezárás" : "Szín választása")
                            }.padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        if expanded {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(0..<12, id: \.self) { index in
                                        let color = theme.paletteColor(index)
                                        Button { var x = a; x.subjectColorMap[Theme.subjectKey(subject)] = index; model.customize(x) } label: {
                                            ZStack {
                                                Circle().fill(color)
                                                if index == selected { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)).foregroundColor(color.contrast) }
                                            }.frame(width: 36, height: 36).overlay(Circle().stroke(index == selected ? c.onSurface : .clear, lineWidth: 3))
                                        }.buttonStyle(.plain).accessibilityLabel("\(subject): \(Theme.subjectPaletteNames[index])")
                                    }
                                }.padding(.leading, 58).padding(.trailing, 16).padding(.bottom, 14).padding(.top, 2)
                            }
                        }
                        if i < subjects.count - 1 { Divider2(leading: 58) }
                    }
                }
                if !a.subjectColorMap.isEmpty {
                    PillButton(text: "Automatikus színek visszaállítása", icon: "arrow.clockwise", tonal: true) { var x = a; x.subjectColorMap = [:]; model.customize(x) }
                }
            }
        }
    }
}

// MARK: Notifications

private struct NotificationSettings: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @State private var allowed = false
    @State private var denied = false

    var body: some View {
        let options = model.notificationOptions
        let c = theme.palette
        VStack(alignment: .leading, spacing: 12) {
            SettingsGroup {
                SettingToggle(title: "Iskolai értesítések", checked: options.enabled, subtitle: "Háttérellenőrzés, amikor az iOS engedi") { enabled in
                    if !enabled { var o = options; o.enabled = false; model.configureNotifications(o); return }
                    Task {
                        let granted = await SchoolNotifications.canNotify() ? true : await SchoolNotifications.requestPermission()
                        allowed = await SchoolNotifications.canNotify()
                        denied = !granted
                        var o = model.notificationOptions; o.enabled = granted && allowed; model.configureNotifications(o)
                    }
                }
            }
            if denied || (options.enabled && !allowed) {
                Text("Az értesítéseket az iOS Beállításokban is engedélyezned kell.").m3(.bodySmall).foregroundColor(c.error)
            }
            NotificationBackgroundInfo(enabled: options.enabled && allowed && model.signedIn)
            SettingsLabel("Miről kapj értesítést?")
            SettingsGroup {
                ForEach(SchoolEventKind.allCases) { kind in
                    HStack(spacing: 0) {
                        SettingToggle(title: kind.label, checked: options.categories.contains(kind)) { checked in
                            var o = options; if checked { o.categories.insert(kind) } else { o.categories.remove(kind) }; model.configureNotifications(o)
                        }
                        IconButtonM3(icon: "pencil", label: "\(kind.label) szövege") { dialogs.show { TemplateDialog(kind: kind) } }
                    }
                }
            }
            SettingsLabel("Gyengébb jegy határa")
            SettingsGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Segmented(options: (1...4).map { ($0, "\($0)") }, selected: options.badGradeThreshold) { n in var o = options; o.badGradeThreshold = n; model.configureNotifications(o) }
                    SettingsHint("Ennél a jegynél vagy rosszabbnál a gyengébbjegy-szöveg jön.")
                }.padding(.horizontal, 16).padding(.vertical, 8)
            }
            HStack(spacing: 8) {
                PillButton(text: "Próbaértesítés", enabled: options.enabled && allowed, tonal: true) {
                    Task {
                        await SchoolNotifications.post([SchoolEvent(id: "preview-\(Clock.millis())", kind: .Grade,
                            values: ["tantargy": "Matematika", "jegy": "5", "tema": "Mintaértesítés", "tanar": "Minta tanár", "datum": Day.today.description])], options, preview: true)
                    }
                }
                OutlinePillButton(text: "iOS-beállítások") { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) } }
            }
        }
        .task { allowed = await SchoolNotifications.canNotify() }
        .onChange(of: phase) { p in if p == .active { Task { allowed = await SchoolNotifications.canNotify(); SchoolNotifications.schedule() } } }
    }
}

private struct TemplateDialog: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let kind: SchoolEventKind
    @State private var title = ""
    @State private var body_ = ""
    @State private var loaded = false
    var body: some View {
        M3Dialog(icon: "bell", title: kind.label, confirm: "Mentés", confirmEnabled: !title.isBlank && !body_.isBlank, confirmPill: true, onConfirm: {
            var o = model.notificationOptions
            o.titles[kind] = title.trimmingCharacters(in: .whitespacesAndNewlines); o.messages[kind] = body_.trimmingCharacters(in: .whitespacesAndNewlines)
            model.configureNotifications(o); dialogs.dismiss()
        }, onDismiss: { dialogs.dismiss() }) {
            OutlinedField(label: "Cím", text: $title, limit: 120)
            OutlinedField(label: "Üzenet", text: $body_, lines: 3, limit: 500)
            Text("Változók: {tantargy}, {datum}, {tema}" + ([.Grade, .BadGrade].contains(kind) ? ", {jegy}, {tanar}" : kind == .LoggedLesson ? ", {tanar}" : ", {feladat}"))
                .m3(.bodySmall).foregroundColor(theme.palette.onSurfaceVariant)
            TextLink(text: "Alapértelmezett szöveg") { title = kind.defaultTitle; body_ = kind.defaultMessage }
        }
        .onAppear { if !loaded { loaded = true; title = model.notificationOptions.title(kind); body_ = model.notificationOptions.message(kind) } }
    }
}

struct NotificationBackgroundInfo: View {
    @Environment(\.theme) private var theme
    let enabled: Bool
    @State private var refresh = 0
    var body: some View {
        let c = theme.palette
        let _ = refresh
        SettingsGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text("Háttérellenőrzés").m3(.titleSmall)
                Text(BackgroundStatus.lastSuccess > 0 ? "Utolsó sikeres ellenőrzés: " + SchoolTime.format(Date(timeIntervalSince1970: Double(BackgroundStatus.lastSuccess) / 1000), "MM. dd. HH:mm")
                     : "Még nem volt sikeres háttérellenőrzés.").m3(.bodySmall)
                if !BackgroundStatus.error.isBlank { Text(BackgroundStatus.error).m3(.bodySmall).foregroundColor(c.error) }
                OutlinePillButton(text: "Ellenőrzés most", enabled: enabled) {
                    Task { await SchoolNotifications.runCheck(); refresh += 1 }
                }
                SettingsHint("Az iOS maga dönti el, mikor fut a háttérfrissítés (általában 15 perctől néhány óráig), bezárt alkalmazásnál is. Ha az alkalmazást a váltóból felhúzva bezárod, vagy kikapcsolod a Háttérben frissítést, a következő megnyitásig szünetel.")
            }.padding(16)
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in refresh += 1 }
    }
}

// MARK: Live lesson

private struct LiveLessonSettings: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    var body: some View {
        let options = model.notificationOptions
        let c = theme.palette
        SettingsGroup {
            SettingToggle(title: "Visszaszámlálás a tanóra végéig", checked: options.liveLesson, subtitle: "Az elmentett órarend alapján, a háttérben is") {
                var o = options; o.liveLesson = $0; model.configureNotifications(o)
            }
            SettingToggle(title: "Élő tevékenység (Dynamic Island, zárolási képernyő)", checked: options.livePromoted, subtitle: "iOS 16.1-től", enabled: options.liveLesson) {
                var o = options; o.livePromoted = $0; model.configureNotifications(o)
            }
            SettingToggle(title: "Óra előrehaladása", checked: options.liveProgress, enabled: options.liveLesson) {
                var o = options; o.liveProgress = $0; model.configureNotifications(o)
            }
        }
        if options.liveLesson && !options.enabled {
            Text("A működéshez kapcsold be az iskolai értesítéseket is.").m3(.bodySmall).foregroundColor(c.error)
        }
        SettingsLabel("Megjelenés")
        SettingsGroup {
            Segmented(options: [(0, "Monokróm"), (1, "Kék"), (2, "Zöld")], selected: options.liveColor) { i in var o = options; o.liveColor = i; model.configureNotifications(o) }
                .padding(.horizontal, 16).padding(.vertical, 8)
            SettingsLink(title: "Élő értesítés szövege", subtitle: options.liveTitle, icon: "pencil") { dialogs.show { LiveTemplateDialog() } }
        }
        SettingsHint("Az élő tevékenység magától frissül a háttérben; a tanórakezdési jelzés időzített értesítés. Az iOS fókusz módjai elnémíthatják.")
    }
}

private struct LiveTemplateDialog: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var title = ""
    @State private var message = ""
    @State private var loaded = false
    var body: some View {
        M3Dialog(icon: "timer", title: "Tanóra visszaszámlálása", confirm: "Mentés", confirmEnabled: !title.isBlank, confirmPill: true, onConfirm: {
            var o = model.notificationOptions
            o.liveTitle = title.trimmingCharacters(in: .whitespacesAndNewlines); o.liveMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
            model.configureNotifications(o); dialogs.dismiss()
        }, onDismiss: { dialogs.dismiss() }) {
            OutlinedField(label: "Cím", text: $title, limit: 120)
            OutlinedField(label: "Üzenet", text: $message, lines: 2, limit: 500)
            Text("Változók: {tantargy}, {tanar}, {terem}, {tema}, {veg}. A hátralévő időt az iOS külön, folyamatosan frissíti.")
                .m3(.bodySmall).foregroundColor(theme.palette.onSurfaceVariant)
            TextLink(text: "Alapértelmezett szöveg") { title = "{tantargy}"; message = "{terem} · {tanar}" }
        }
        .onAppear { if !loaded { loaded = true; title = model.notificationOptions.liveTitle; message = model.notificationOptions.liveMessage } }
    }
}
