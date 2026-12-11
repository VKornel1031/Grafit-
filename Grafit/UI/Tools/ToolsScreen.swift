import SwiftUI
import WidgetKit

let toolTitles: [(String, String)] = [("simulator", "Mi lenne, ha?"), ("planner", "Tanulási terv"), ("stats", "Statisztikák"),
    ("calendar", "Naptár"), ("accounts", "Fiókok"), ("search", "Keresés"), ("prep", "Dolgozatfelkészülés"), ("widgets", "Widgetek"),
    ("recap", "A hónapod"), ("changes", "Órarend-változások"), ("catchup", "Hiányoztam"),
    ("workload", "Terheléstérkép"), ("excuses", "Igazoláskövető"), ("rooms", "Teremkereső")]
func toolTitle(_ key: String) -> String { toolTitles.first { $0.0 == key }?.1 ?? "Eszközök" }

private let toolIcons = ["planner": "checklist", "prep": "book", "catchup": "clock.arrow.circlepath", "search": "magnifyingglass",
    "stats": "chart.bar", "excuses": "doc.text", "calendar": "calendar", "changes": "arrow.left.arrow.right",
    "workload": "chart.bar.xaxis", "rooms": "mappin.and.ellipse", "accounts": "person.2", "widgets": "square.grid.2x2"]
private let toolGroups: [(String, [String])] = [("Tanulás", ["planner", "prep", "catchup", "search"]),
    ("Jegyek és hiányzás", ["stats", "excuses"]),
    ("Naptár és órarend", ["calendar", "changes", "workload", "rooms"]),
    ("Egyéb", ["accounts", "widgets"])]
private let toolDescriptions = ["planner": "Saját feladatok, hétre bontva", "prep": "Jegyzet és ellenőrzőpontok",
    "catchup": "Ami a hiányzásod alatt történt", "search": "Gyors keresés a mentett adatokban", "stats": "Átlagok, eloszlás, hiányzás",
    "excuses": "Hiányzások határidővel", "calendar": "Órák, feladatok és export", "changes": "Terem, tanár, időpont",
    "workload": "Két hét terhelése egy nézetben", "rooms": "Saját alaprajz, megjelölt termek", "accounts": "Több KRÉTA-fiók egy helyen",
    "widgets": "Kezdőképernyős kártyák"]

func shortDay(_ d: Day) -> String { d.format("MMM d.") }
func newEntry(_ day: Day = .today) -> StudyEntry { StudyEntry(id: UUID().uuidString, title: "", date: day.description) }

struct ToolsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: 0), spacing: 10, alignment: .top),
              count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        let p = theme.palette
        VStack(spacing: 0) {
            if let message = model.toolsMessage {
                Text(message).m3(.bodySmall).padding(.horizontal, 16).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Capsule().fill(p.secondaryContainer)).foregroundColor(p.onSecondaryContainer)
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    .onTapGesture { model.toolsMessage = nil }
            }
            Group {
                switch nav.tool {
                case "simulator": SimulatorScreen(initialSubject: nil)
                case "planner": PlannerScreen()
                case "stats": StatisticsScreen()
                case "calendar": CalendarScreen()
                case "accounts": AccountsScreen()
                case "search": SearchScreen()
                case "prep": PreparationScreen()
                case "widgets": WidgetSettings()
                case "recap": MonthlyRecapScreen()
                case "changes": TimetableChangesScreen()
                case "catchup": CatchUpScreen()
                case "workload": WorkloadScreen()
                case "excuses": ExcusesScreen()
                case "rooms": RoomFinderScreen()
                default: hub
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var hub: some View {
        let c = theme.palette
        return ToolPage {
            VStack(alignment: .leading, spacing: 2) {
                Text("A te iskolai eszköztárad").m3(.headlineSmall, .semibold)
                Text("Tanulás, jegyek, naptár és még sok más, egy helyen.").m3(.bodyMedium).foregroundColor(c.onSurfaceVariant)
            }.padding(.leading, 4).padding(.bottom, 2)
            Button { nav.tool = "recap" } label: {
                HStack(spacing: 0) {
                    ZStack { Circle().fill(c.surface.opacity(0.7)); Image(systemName: "sparkles").foregroundColor(c.primary) }.frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Havi összefoglaló").m3(.labelMedium).foregroundColor(c.onPrimaryContainer.opacity(0.8))
                        Text(toolTitle("recap")).m3(.titleLarge, .semibold).foregroundColor(c.onPrimaryContainer)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 16)
                    Image(systemName: "chevron.right").foregroundColor(c.onPrimaryContainer)
                }
                .padding(20)
                .background(LinearGradient(colors: [c.primaryContainer, c.tertiaryContainer.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(theme.extraLarge)
            }.buttonStyle(PressScale())
            ForEach(toolGroups, id: \.0) { group in
                ToolLabel(group.0)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                    ForEach(group.1, id: \.self) { key in
                        ToolTile(title: toolTitle(key), description: toolDescriptions[key] ?? "", icon: toolIcons[key] ?? "square") { nav.tool = key }
                    }
                }
            }
        }
    }
}

private struct ToolTile: View {
    @Environment(\.theme) private var theme
    let title: String, description: String, icon: String
    let action: () -> Void
    var body: some View {
        let c = theme.palette
        GrafitCard(onClick: action) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack { theme.medium.fill(c.primaryContainer); Image(systemName: icon).font(.system(size: 20)).foregroundColor(c.onPrimaryContainer) }
                    .frame(width: 40, height: 40)
                Spacer().frame(height: 2)
                Text(title).m3(.titleSmall, .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                Text(description).m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }.padding(14).frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        }
    }
}

// MARK: Planner

struct PlannerScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var week = Day.today

    var body: some View {
        let c = theme.palette
        let monday = week.monday
        let sunday = monday.adding(days: 6)
        let weekEntries = model.study.entries.filter { $0.kind != "checklist" && (Day(string: $0.date).map { $0 >= monday && $0 <= sunday } ?? false) }
        let done = weekEntries.filter(\.done).count
        ToolPage {
            ToolHero(icon: "checklist", title: weekEntries.isEmpty ? "Tiszta lap ezen a héten" : "\(done) / \(weekEntries.count) kész",
                     subtitle: "Saját feladatok, tanulás és események, a KRÉTA teendői mellett.") {
                if !weekEntries.isEmpty { M3Progress(value: Double(done) / Double(weekEntries.count), track: c.surface.opacity(0.6), height: 8) }
            }
            PeriodSwitcher(label: "\(shortDay(monday)) – \(shortDay(sunday))", previous: { week = monday.adding(days: -7) },
                           next: { week = monday.adding(days: 7) }, today: { week = .today })
            PillButton(text: "Saját feladat / tanulás hozzáadása", icon: "plus") {
                edit(newEntry((monday...sunday).contains(.today) ? .today : monday))
            }
            ForEach(0..<7, id: \.self) { offset in
                let day = monday.adding(days: offset)
                let entries = model.study.entries.filter { $0.date == day.description && $0.kind != "checklist" }.sorted { $0.time < $1.time }
                let school = (model.data?.tasks ?? []).filter { $0.date == day.description && ["Házi feladat", "Dolgozat"].contains($0.kind) }
                HStack(spacing: 8) {
                    Text(Fmt.capitalized(day.format("EEEE, MMM d."))).m3(.titleSmall, .semibold).foregroundColor(day == .today ? c.primary : c.onSurface)
                    if day == .today { StatusChip(text: "Ma") }
                }.padding(.leading, 4).padding(.top, 8)
                if entries.isEmpty && school.isEmpty {
                    Text("Nincs saját terv.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant).padding(.leading, 4)
                }
                ForEach(entries) { entry in EntryRow(entry: entry, onToggle: { model.toggleEntry(entry.id) }, onEdit: { edit(entry) }) }
                ForEach(school) { task in
                    ToolListItem(title: "\(task.kind) · \(task.subject)", subtitle: task.plainText,
                                 leading: { ToolIconBadge(icon: task.kind == "Dolgozat" ? "questionmark.square" : "doc.plaintext") },
                                 trailing: { TextLink(text: "Tervezek") {
                                     var e = newEntry(day)
                                     e.title = String("\(task.kind): \(task.subject)".prefix(160)); e.subject = task.subject
                                     e.notes = task.plainText; e.kind = "study"; e.examKey = task.kind == "Dolgozat" ? taskKey(task) : ""
                                     edit(e)
                                 } }, supporting: { EmptyView() }, hasTrailing: true)
                }
            }
        }
    }

    private func edit(_ entry: StudyEntry) { showEntryEditor(entry, dialogs: dialogs, model: model, delete: true) }
}

struct EntryRow: View {
    @Environment(\.theme) private var theme
    let entry: StudyEntry
    let onToggle: () -> Void
    let onEdit: () -> Void
    var body: some View {
        let c = theme.palette
        ToolListItem(title: entry.title,
                     subtitle: [entry.time, entry.subject, "\(entry.minutes) perc"].filter { !$0.isBlank }.joined(separator: " · "),
                     onClick: onEdit,
                     leading: {
                         Button(action: onToggle) {
                             Image(systemName: entry.done ? "checkmark.square.fill" : "square").font(.system(size: 22))
                                 .foregroundColor(entry.done ? c.primary : c.onSurfaceVariant).frame(width: 40, height: 40)
                         }.buttonStyle(.plain).accessibilityLabel(entry.done ? "Kész" : "Nincs kész")
                     },
                     trailing: { SubjectDot(subject: entry.subject).padding(.leading, 8) },
                     supporting: { EmptyView() }, hasTrailing: !entry.subject.isBlank)
    }
}

/// The "Saját terv" dialog.
struct EntryEditor: View {
    @Environment(\.theme) private var theme
    let initial: StudyEntry
    let onDismiss: () -> Void
    let onSave: (StudyEntry) -> Void
    let onDelete: () -> Void
    @State private var title: String
    @State private var subject: String
    @State private var date: String
    @State private var time: String
    @State private var minutes: String
    @State private var notes: String
    @State private var kind: String
    @State private var reminder: Int

    init(initial: StudyEntry, onDismiss: @escaping () -> Void, onSave: @escaping (StudyEntry) -> Void, onDelete: @escaping () -> Void) {
        self.initial = initial; self.onDismiss = onDismiss; self.onSave = onSave; self.onDelete = onDelete
        _title = State(initialValue: initial.title); _subject = State(initialValue: initial.subject)
        _date = State(initialValue: initial.date); _time = State(initialValue: initial.time)
        _minutes = State(initialValue: String(initial.minutes)); _notes = State(initialValue: initial.notes)
        _kind = State(initialValue: initial.kind); _reminder = State(initialValue: initial.reminder)
    }

    private var validTime: Bool {
        if time.isBlank { return true }
        let parts = time.split(separator: ":")
        guard parts.count == 2, parts[0].count == 2, parts[1].count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return false }
        return (0..<24).contains(h) && (0..<60).contains(m)
    }
    private var valid: Bool { !title.isBlank && Day(string: date) != nil && date.count == 10 && validTime && (Int(minutes).map { (5...720).contains($0) } ?? false) }

    var body: some View {
        let kinds = [("task", "Feladat"), ("study", "Tanulás"), ("event", "Esemény")] + (initial.examKey.isBlank ? [] : [("checklist", "Ellenőrzőpont")])
        M3Dialog(title: "Saját terv", confirm: "Mentés", confirmEnabled: valid, onConfirm: {
            var e = initial
            e.title = title.trimmingCharacters(in: .whitespacesAndNewlines); e.subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
            e.date = date; e.time = time; e.minutes = Int(minutes) ?? 30; e.kind = kind; e.notes = notes; e.reminder = reminder
            onSave(e)
        }, onDismiss: onDismiss) {
            OutlinedField(label: "Cím", text: $title, limit: 160)
            OutlinedField(label: "Tantárgy (opcionális)", text: $subject, limit: 120)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(kinds, id: \.0) { k in FilterChip(label: k.1, selected: kind == k.0) { kind = k.0 } } }
            }
            OutlinedField(label: "Dátum: ÉÉÉÉ-HH-NN", text: $date, keyboard: .numbersAndPunctuation, limit: 10)
            OutlinedField(label: "Időpont: ÓÓ:PP (üres = egész nap)", text: $time, keyboard: .numbersAndPunctuation, limit: 5)
            OutlinedField(label: "Időtartam percben (5–720)", text: Binding(get: { minutes }, set: { minutes = String($0.filter(\.isNumber).prefix(3)) }), keyboard: .numberPad)
            OutlinedField(label: "Jegyzet", text: $notes, lines: 3, limit: 12000)
            Text("Emlékeztető").m3(.bodyLarge).foregroundColor(theme.palette.onSurface)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([(-1, "Nincs"), (0, "Kezdéskor"), (15, "15 perccel"), (60, "1 órával")], id: \.0) { value in
                        FilterChip(label: value.1, selected: reminder == value.0) {
                            reminder = value.0
                            if value.0 >= 0 { Task { if !(await SchoolNotifications.canNotify()) { _ = await SchoolNotifications.requestPermission() } } }
                        }
                    }
                }
            }
            Text("Az iOS a háttérben ütemezett emlékeztetőt értesítésként küldi. Időpont nélkül 08:00 az alap.").m3(.bodySmall)
            TextLink(text: "Terv törlése", action: onDelete)
        }
    }
}

// MARK: Statistics

struct StatisticsScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @State private var reveal: Bool?

    var body: some View {
        let c = theme.palette
        if let data = model.data {
            let shown = reveal ?? !model.appearance.hideGrades
            let groups = data.gradeSummaries().filter { average($0.grades) != nil }.sorted { (average($0.grades) ?? 0) > (average($1.grades) ?? 0) }
            ToolPage {
                if !shown {
                    ToolHero(icon: "eye.slash", title: "A jegyeid el vannak rejtve", subtitle: "A statisztikák megmutatják az átlagaidat.") {
                        PillButton(text: "Jegystatisztikák felfedése") { reveal = true }
                    }
                } else {
                    ToolHero(icon: "chart.bar", title: Fmt.avg(data.annualAverage()), subtitle: "Éves átlag, tantárgyanként egyenlő súllyal") {
                        HStack(spacing: 8) {
                            if let first = groups.first { StatusChip(text: "Erősség: \(first.name)", container: c.surface.opacity(0.8), content: c.onSurface) }
                            if groups.count > 1, let last = groups.last { StatusChip(text: "Fejlesztendő: \(last.name)", container: c.surface.opacity(0.8), content: c.onSurface) }
                        }
                    }
                    ToolCard {
                        ToolCardTitle(icon: "star", title: "Jegyeloszlás")
                        let counts = (1...5).map { n in data.grades.filter { $0.number == n && $0.valueType == "Osztalyzat" }.count }
                        let maxCount = max(counts.max() ?? 1, 1)
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach(0..<5, id: \.self) { i in
                                VStack(spacing: 0) {
                                    Text("\(counts[i])").m3(.labelMedium).foregroundColor(c.onSurfaceVariant)
                                    theme.small.fill(theme.gradeAccent(i + 1) ?? c.primary)
                                        .frame(height: 8 + 80 * CGFloat(counts[i]) / CGFloat(maxCount)).padding(.vertical, 4)
                                    Text("\(i + 1)").m3(.titleSmall, .semibold)
                                }.frame(maxWidth: .infinity)
                            }
                        }.frame(height: 128, alignment: .bottom)
                    }
                    ToolCard {
                        ToolCardTitle(icon: "graduationcap", title: "Tantárgyi átlagok")
                        ForEach(groups, id: \.name) { StatisticBar(title: $0.name, value: average($0.grades), detail: "\($0.grades.filter { $0.number != nil }.count) jegy", subject: true) }
                    }
                    let months = monthlyGradeStats(data.grades)
                    if !months.isEmpty {
                        ToolCard {
                            ToolCardTitle(icon: "chart.xyaxis.line", title: "Havi súlyozott átlag")
                            ForEach(months, id: \.month) { m in StatisticBar(title: monthLabel(m.month), value: m.average, detail: "\(m.count) jegy") }
                        }
                    }
                }
                ToolCard {
                    ToolCardTitle(icon: "calendar.badge.exclamationmark", title: "Hiányzások")
                    let values = [("Igazolt", data.absences.filter { $0.state == "Igazolt" }.count), ("Igazolatlan", data.absences.filter { $0.state == "Igazolatlan" }.count),
                                  ("Igazolásra vár", data.absences.filter { $0.state == "Igazolando" }.count), ("Késés", data.absences.reduce(0) { $0 + $1.minutes })]
                    HStack(alignment: .top) {
                        ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                            VStack(spacing: 2) {
                                Text(i == 3 ? "\(v.1) p" : "\(v.1)").m3(.titleLarge, .semibold).foregroundColor(i == 1 && v.1 > 0 ? c.error : c.onSurface)
                                Text(v.0).m3(.labelSmall).foregroundColor(c.onSurfaceVariant).multilineTextAlignment(.center)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                    let byMonth = Dictionary(grouping: data.absences.filter { $0.date.count >= 7 }) { String($0.date.prefix(7)) }
                    ForEach(byMonth.keys.sorted(), id: \.self) { month in
                        let items = byMonth[month] ?? []
                        HStack {
                            Text(monthLabel(month)).m3(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(items.count) mulasztás · \(items.reduce(0) { $0 + $1.minutes }) perc késés").m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                        }
                    }
                }
            }
        }
    }
}

func monthLabel(_ ym: String) -> String {
    Day(string: ym + "-01").map { $0.format("yyyy. MMMM") } ?? ym
}

struct StatisticBar: View {
    @Environment(\.theme) private var theme
    let title: String
    let value: Double?
    let detail: String
    var subject = false
    var body: some View {
        let c = theme.palette
        let accent = value.flatMap { theme.gradeAccent(Int($0.rounded())) } ?? c.primary
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                if subject { SubjectDot(subject: title).padding(.trailing, 8) }
                Text(title).m3(.bodyMedium, .medium).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Text(detail).m3(.labelSmall).foregroundColor(c.onSurfaceVariant).padding(.horizontal, 8)
                Text(Fmt.avg(value)).m3(.titleSmall, .semibold)
            }
            M3Progress(value: (value ?? 0) / 5, color: accent, track: c.surfaceContainerHighest, height: 8)
        }
    }
}

// MARK: Calendar

struct CalendarScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var selected = Day.today
    @State private var mode = "month"

    var body: some View {
        let c = theme.palette
        let all = model.data.map { calendarItems($0, model.study) } ?? []
        let label: String = {
            switch mode {
            case "month": return selected.format("yyyy. MMMM")
            case "week": let m = selected.monday; return "\(shortDay(m)) – \(shortDay(m.adding(days: 6)))"
            default: return selected.format("yyyy. MMMM d., EEEE")
            }
        }()
        let rangeStart = mode == "week" ? selected.monday : selected
        let rangeEnd = mode == "week" ? rangeStart.adding(days: 7) : rangeStart.adding(days: 1)
        let shown = all.filter { Day($0.start) >= rangeStart && Day($0.start) < rangeEnd }
        ToolPage {
            HStack(spacing: 8) {
                ForEach([("day", "Nap"), ("week", "Hét"), ("month", "Hónap")], id: \.0) { m in FilterChip(label: m.1, selected: mode == m.0, expand: true) { mode = m.0 } }
            }
            PeriodSwitcher(label: label, previous: { move(-1) }, next: { move(1) }, today: { selected = .today })
            if mode != "day" {
                let first = mode == "month" ? Day(year: selected.year, month: selected.month, day: 1).monday : selected.monday
                let eventDays = Set(all.map { Day($0.start) })
                ToolCard {
                    HStack(spacing: 0) {
                        ForEach(["H", "K", "Sze", "Cs", "P", "Szo", "V"], id: \.self) { Text($0).m3(.labelSmall).foregroundColor(c.onSurfaceVariant).frame(maxWidth: .infinity) }
                    }
                    ForEach(0..<(mode == "month" ? 6 : 1), id: \.self) { week in
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { weekday in
                                let day = first.adding(days: week * 7 + weekday)
                                let isSelected = day == selected
                                Button { selected = day } label: {
                                    VStack(spacing: 2) {
                                        Text("\(day.day)").m3(.bodyMedium)
                                            .foregroundColor(isSelected ? c.onPrimary : (day.month != selected.month && mode == "month") ? c.onSurfaceVariant.opacity(0.5) : c.onSurface)
                                        Circle().fill(eventDays.contains(day) ? (isSelected ? c.onPrimary : c.primary) : .clear).frame(width: 5, height: 5)
                                    }
                                    .padding(.vertical, 7).frame(maxWidth: .infinity)
                                    .background(Capsule().fill(isSelected ? c.primary : .clear))
                                    .overlay(Capsule().stroke(day == .today && !isSelected ? c.primary : .clear, lineWidth: 1))
                                    .padding(2)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                PillButton(text: "Saját esemény", icon: "plus") {
                    var e = newEntry(selected); e.kind = "event"
                    showEntryEditor(e, dialogs: dialogs, model: model, delete: true)
                }
                PillButton(text: "Hét letöltése", icon: "arrow.down.to.line", enabled: !model.busy && !model.demo, tonal: true) { model.selectDate(selected) }
            }
            ToolLabel(mode == "week" ? "A hét eseményei" : Fmt.capitalized(selected.format("MMMM d., EEEE")))
            if shown.isEmpty { ToolEmpty(icon: "calendar.badge.checkmark", text: "Erre az időszakra nincs mentett esemény.") }
            ForEach(shown) { item in
                ToolListItem(title: item.title,
                             subtitle: "\(mode == "week" ? shortDay(Day(item.start)) + " · " : "")\(item.allDay ? "Egész nap" : SchoolTime.time(item.start)) · \(item.kind)",
                             icon: item.kind == "Órarend" ? "graduationcap" : item.kind == "Dolgozat" ? "questionmark.square" : item.kind == "Házi feladat" ? "doc.plaintext" : "calendar") {
                    detail(item)
                }
            }
            ToolNote("A naptár az elmentett órákat és feladatokat mutatja. Más hetek adatait a „Hét letöltése” gombbal kérheted le.")
            CalendarExportCard()
        }
        .onAppear { if CalendarSync.permitted { model.loadCalendars() } }
    }

    private func move(_ step: Int) {
        switch mode {
        case "month": let ym = YearMonth(selected).adding(months: step); selected = Day(year: ym.year, month: ym.month, day: min(selected.day, 28))
        case "week": selected = selected.adding(days: 7 * step)
        default: selected = selected.adding(days: step)
        }
    }

    private func detail(_ item: CalendarItem) {
        let c = theme.palette
        let entry = model.study.entries.first { "personal:\($0.id)" == item.key }
        dialogs.show {
            M3Dialog(title: item.title, confirm: "Bezárás", dismissLabel: nil, onConfirm: { dialogs.dismiss() }, maxHeight: 400) {
                StatusChip(text: item.kind)
                Text(item.allDay ? "\(Day(item.start)) · Egész nap" : "\(SchoolTime.format(item.start, "yyyy. MM. dd. HH:mm")) – \(SchoolTime.format(item.end, "yyyy. MM. dd. HH:mm"))")
                    .m3(.bodyMedium).foregroundColor(c.primary)
                Text(item.key.hasPrefix("personal:") ? item.notes : item.notes.strippingHTML).m3(.bodyMedium)
                if let entry {
                    TextLink(text: "Szerkesztés") { dialogs.dismiss(); showEntryEditor(entry, dialogs: dialogs, model: model, delete: true) }
                }
            }
        }
    }
}

private struct CalendarExportCard: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var permitted = CalendarSync.permitted
    var body: some View {
        let c = theme.palette
        let study = model.study
        ToolCard {
            ToolCardTitle(icon: "arrow.triangle.2.circlepath", title: "Google Naptár / készüléknaptár")
            if model.demo { Text("Bemutató módból nem exportálunk valódi naptárba.").m3(.bodyMedium) }
            Text("Válassz egy írható naptárat (iCloud, Google vagy más, az iOS-ben beállított fiók). Az iOS fiókszinkronja továbbítja az eseményeket a felhőbe. A következő 90 nap mentett adatai egyirányúan frissülnek, más alkalmazás eseményeit nem módosítjuk.")
                .m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
            if !permitted {
                PillButton(text: "Naptárengedély kérése") {
                    Task { _ = await CalendarSync.requestAccess(); permitted = CalendarSync.permitted; model.loadCalendars() }
                }
            } else {
                if model.calendars.isEmpty {
                    Text("Nem található írható naptár. Adj hozzá Google- vagy iCloud-naptárat az iOS Beállítások › Naptár › Fiókok alatt.").m3(.bodyMedium)
                }
                ForEach(model.calendars) { calendar in
                    Button { var s = model.study; s.calendarId = calendar.id; s.calendarSync = false; model.updateStudy(s) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: study.calendarId == calendar.id ? "largecircle.fill.circle" : "circle").font(.system(size: 20))
                                .foregroundColor(study.calendarId == calendar.id ? c.primary : c.onSurfaceVariant).frame(width: 40, height: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("\(calendar.google ? "Google · " : "")\(calendar.name)").m3(.bodyMedium).foregroundColor(c.onSurface)
                                Text(calendar.account).m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Text("Exportált kategóriák").m3(.labelLarge).foregroundColor(c.primary)
                FlowLayout {
                    ForEach(["Órarend", "Házi feladat", "Dolgozat", "Tanulás", "Saját feladat", "Saját esemény"], id: \.self) { kind in
                        FilterChip(label: kind, selected: study.calendarKinds.contains(kind)) {
                            var s = model.study
                            if s.calendarKinds.contains(kind) { s.calendarKinds.remove(kind) } else { s.calendarKinds.insert(kind) }
                            model.updateStudy(s)
                        }
                    }
                }
                SettingToggle(title: "Automatikus export", checked: study.calendarSync, subtitle: "A háttérfrissítéssel együtt, amikor az iOS engedi") { enabled in
                    var s = model.study; s.calendarSync = enabled && !s.calendarId.isEmpty && !model.demo; model.updateStudy(s)
                }
                PillButton(text: "Szinkronizálás most", icon: "arrow.triangle.2.circlepath", enabled: study.calendarSync, tonal: true) { model.refreshPersonalIntegrations() }
                TextLink(text: "Grafit-események eltávolítása ebből a naptárból", enabled: !study.calendarId.isEmpty) {
                    dialogs.show {
                        M3Dialog(title: "Grafit-események törlése?", confirm: "Törlés", onConfirm: { dialogs.dismiss(); model.removeCalendarExports() }, onDismiss: { dialogs.dismiss() }) {
                            Text("Csak az ehhez a Grafit-fiókhoz tartozó exportok törlődnek a kijelölt naptárból. Az automatikus export kikapcsol.").m3(.bodyMedium)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Accounts

struct AccountsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    var body: some View {
        let c = theme.palette
        ToolPage {
            ToolHero(icon: "person.2", title: "Mentett fiókok", subtitle: "Minden fiók munkamenete külön, titkosítva marad a készüléken. Az értesítések és a widgetek az aktív fiókot használják.") {
                PillButton(text: "Másik KRÉTA-fiók hozzáadása", icon: "person.badge.plus", enabled: !model.busy && !model.profileBusy) { openLogin(model, nav) }
            }
            if model.savedAccounts.isEmpty { ToolEmpty(icon: "person", text: "Még nincs mentett fiók.") }
            ForEach(model.savedAccounts, id: \.key) { account in
                let active = account.key == model.activeAccount && !model.demo
                ToolListItem(title: account.name, subtitle: String(account.key.split(separator: ":").first ?? ""),
                             leading: {
                                 Text(String(account.name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()).m3(.bodyLarge, .semibold)
                                     .foregroundColor(active ? c.onPrimary : c.onSecondaryContainer)
                                     .frame(width: 40, height: 40).background(Circle().fill(active ? c.primary : c.secondaryContainer))
                             },
                             trailing: {
                                 if active { StatusChip(text: "Aktív", container: c.primaryContainer, content: c.onPrimaryContainer) }
                                 else {
                                     HStack(spacing: 0) {
                                         TextLink(text: "Váltás", enabled: !model.busy && !model.profileBusy) { model.switchAccount(account.key) }
                                         IconButtonM3(icon: "trash", label: "Elfelejtés", enabled: !model.busy && !model.profileBusy) { forget(account.key) }
                                     }
                                 }
                             }, supporting: { EmptyView() }, hasTrailing: true)
            }
        }
    }
    private func forget(_ key: String) {
        dialogs.show {
            M3Dialog(title: "Fiók elfelejtése?", confirm: "Elfelejtés", onConfirm: { model.forgetAccount(key); dialogs.dismiss() }, onDismiss: { dialogs.dismiss() }) {
                Text("A mentett munkamenet és gyorsítótár törlődik a fióklistából. A saját helyi profil és tanulási terv megmarad.").m3(.bodyMedium)
            }
        }
    }
}

// MARK: Search

struct SearchScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var query = ""
    @State private var hits: [SearchHit] = []

    var body: some View {
        let c = theme.palette
        let hidden = model.appearance.hideGrades
        ToolPage {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(c.onSurfaceVariant)
                TextField("Tantárgy, tanár, feladat, tananyag…", text: Binding(get: { query }, set: { query = String($0.prefix(200)) }))
                    .font(.system(size: 16)).autocorrectionDisabled()
                if !query.isEmpty { IconButtonM3(icon: "xmark", label: "Keresés törlése") { query = "" } }
            }
            .padding(.leading, 16).frame(minHeight: 56)
            .overlay(Capsule().stroke(c.outline, lineWidth: 1))
            if !query.isBlank && !hits.isEmpty { ToolLabel("\(hits.count) találat") }
            if hits.isEmpty {
                ToolEmpty(icon: query.isBlank ? "text.magnifyingglass" : "magnifyingglass",
                          text: query.isBlank ? "Írj be keresőkifejezést. Órákban, feladatokban, jegyekben és saját terveidben keresünk." : "Nincs találat a mentett adatokban.")
            }
            ForEach(hits) { hit in
                ToolListItem(title: hit.grade != nil && hidden ? hit.grade!.subject : hit.title, subtitle: "\(hit.kind) · \(hit.date)",
                             onClick: { open(hit) },
                             leading: { ToolIconBadge(icon: hit.grade != nil ? "star" : hit.lesson != nil ? "graduationcap" : hit.entry != nil ? "checklist" :
                                                        hit.task?.kind == "Dolgozat" ? "questionmark.square" : "doc.plaintext") },
                             trailing: { EmptyView() },
                             supporting: { if !hit.body.isBlank { Text(hit.body.strippingHTML).m3(.bodySmall).lineLimit(2) } })
            }
            ToolNote("Helyi keresés a mentett adatokban. Elrejtett jegyeknél az értékek nem látszanak a találatokban.")
        }
        .task(id: "\(query)|\(model.data?.syncedAt ?? 0)|\(model.study.entries.count)|\(hidden)") {
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            hits = model.data.map { searchSchool($0, model.study, query, hideGradeValues: hidden) } ?? []
        }
    }

    private func open(_ hit: SearchHit) {
        if let task = hit.task { showMessageDetail(task, dialogs); return }
        if let lesson = hit.lesson { showLessonDetail(lesson, tasks: model.data?.tasks ?? [], dialogs: dialogs); return }
        let c = theme.palette
        dialogs.show {
            M3Dialog(title: hit.grade != nil && model.appearance.hideGrades ? hit.grade!.subject : hit.title, confirm: "Bezárás", dismissLabel: nil,
                     onConfirm: { dialogs.dismiss() }, maxHeight: 400) {
                Text("\(hit.kind) · \(hit.date)").m3(.bodyMedium).foregroundColor(c.primary)
                Text(hit.entry != nil ? hit.body : hit.body.strippingHTML).m3(.bodyMedium)
                if let entry = hit.entry {
                    TextLink(text: "Szerkesztés") { dialogs.dismiss(); showEntryEditor(entry, dialogs: dialogs, model: model, delete: true) }
                }
            }
        }
    }
}

func showLessonDetail(_ lesson: Lesson, tasks: [SchoolTask], dialogs: DialogCenter) {
    dialogs.show { LessonDetailDialog(lesson: lesson, tasks: tasks) }
}

struct LessonDetailDialog: View {
    @EnvironmentObject var dialogs: DialogCenter
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    let lesson: Lesson
    let tasks: [SchoolTask]
    var body: some View {
        let c = theme.palette
        let assignments = assignmentsForLesson(lesson, tasks: tasks)
        M3Dialog(title: lesson.subject, confirm: "Bezárás", dismissLabel: nil, onConfirm: { dialogs.dismiss() }, maxHeight: 440) {
            Text("\(lesson.day) · \(SchoolTime.time(lesson.start))–\(SchoolTime.time(lesson.end))").m3(.labelLarge)
            if !lesson.room.isBlank {
                TextLink(text: "Terem: \(lesson.room) · keresés az alaprajzon") { dialogs.dismiss(); nav.room = lesson.room; nav.openTool("rooms") }
            }
            if !lesson.teacher.isBlank { Text("Tanár: \(lesson.teacher)").m3(.bodyMedium) }
            if !lesson.state.isBlank {
                Text(lesson.state == "Elmaradt" ? "Elmaradt tanóra" : lesson.state).m3(.bodyMedium).foregroundColor(lesson.state == "Elmaradt" ? c.error : c.onSurfaceVariant)
            }
            Text("Tananyag").m3(.titleSmall)
            Text(lesson.topic.strippingHTML.ifBlank("Nincs megadott tananyag.")).m3(.bodyMedium).textSelection(.enabled)
            Divider2()
            Text("Az órához rendelt házi feladat").m3(.titleSmall)
            if !assignments.linkedHomework.isEmpty { ForEach(assignments.linkedHomework) { TaskDetailsText(task: $0) } }
            else if assignments.missingLinkedHomework { Text("A KRÉTA feladatot jelöl ehhez az órához, de annak részletei még nem érhetők el a mentett adatokban. Próbálj kézi frissítést.").m3(.bodyMedium) }
            else { Text("Nincs letöltött, közvetlenül ehhez az órához rendelt házi feladat.").m3(.bodyMedium) }
            if !assignments.dueThatDay.isEmpty {
                Divider2()
                Text("Ebből a tantárgyból erre a napra esedékes").m3(.titleSmall)
                ForEach(assignments.dueThatDay) { TaskDetailsText(task: $0); Divider2() }
            }
            Text("A részletek az utoljára letöltött adatokon alapulnak.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
        }
    }
}

// MARK: Preparation

private struct DateBadge: View {
    @Environment(\.theme) private var theme
    let date: String
    var body: some View {
        let c = theme.palette
        let parsed = Day(string: date)
        VStack(spacing: 0) {
            Text(parsed.map { "\($0.day)" } ?? "—").m3(.titleMedium, .semibold)
            Text(parsed.map { $0.format("MMM").trimmingCharacters(in: CharacterSet(charactersIn: ".")) } ?? "").m3(.labelSmall)
        }
        .foregroundColor(c.onPrimaryContainer).frame(width: 48, height: 48).background(theme.medium.fill(c.primaryContainer))
    }
}

struct PreparationScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var selected: SchoolTask?
    @State private var note = ""

    var body: some View {
        let c = theme.palette
        let today = Day.today.description
        ToolPage {
            if let exam = selected {
                TextLink(text: "Dolgozatok", icon: "arrow.left") { selected = nil }
                ToolHero(icon: "questionmark.square", title: exam.subject, subtitle: exam.date) { Text(exam.plainText).m3(.bodyMedium).foregroundColor(c.onPrimaryContainer) }
                ToolCard {
                    ToolCardTitle(icon: "square.and.pencil", title: "Saját jegyzet")
                    OutlinedField(label: "", text: $note, placeholder: "Mit kell átnézni?", lines: 4, limit: 16000)
                    PillButton(text: "Jegyzet mentése", icon: "square.and.arrow.down") {
                        var s = model.study; s.examNotes[taskKey(exam)] = note; model.updateStudy(s)
                    }
                }
                let examDay = Day(string: exam.date) ?? .today
                ToolCard {
                    ToolCardTitle(icon: "checklist", title: "Teendők")
                    HStack(spacing: 8) {
                        PillButton(text: "Tanulási blokk", icon: "plus", tonal: true) {
                            var e = newEntry(examDay); e.title = "Felkészülés: \(exam.subject)"; e.subject = exam.subject; e.kind = "study"; e.examKey = taskKey(exam)
                            showEntryEditor(e, dialogs: dialogs, model: model, delete: true)
                        }
                        PillButton(text: "Ellenőrzőpont", icon: "flag", tonal: true) {
                            var e = newEntry(examDay); e.title = "Új ellenőrzőpont"; e.subject = exam.subject; e.kind = "checklist"; e.examKey = taskKey(exam)
                            model.saveEntry(e)
                        }
                    }
                }
                ForEach(model.study.entries.filter { $0.examKey == taskKey(exam) }) { entry in
                    EntryRow(entry: entry, onToggle: { model.toggleEntry(entry.id) }, onEdit: { showEntryEditor(entry, dialogs: dialogs, model: model, delete: true) })
                }
                let topics = (model.data?.lessons ?? []).filter { lesson in
                    let same: Bool
                    if let a = exam.subjectId, let b = lesson.subjectId { same = a.split(separator: ",").first == b.split(separator: ",").first }
                    else { same = searchKey(exam.subject) == searchKey(lesson.subject) }
                    return same && lesson.day >= examDay.adding(days: -30) && lesson.day <= examDay && !lesson.topic.isBlank
                }.map(\.topic).distinct()
                ToolCard {
                    ToolCardTitle(icon: "book", title: "Tananyag az elmúlt 30 napból")
                    if topics.isEmpty { Text("Nincs ehhez a dolgozathoz letöltött tananyag.").m3(.bodyLarge).foregroundColor(c.onSurfaceVariant) }
                    ForEach(topics, id: \.self) { topic in
                        HStack(alignment: .top, spacing: 10) {
                            Circle().fill(c.primary).frame(width: 6, height: 6).padding(.top, 7)
                            Text(topic.strippingHTML).m3(.bodyMedium)
                        }
                    }
                }
            } else {
                let exams = (model.data?.tasks ?? []).filter { $0.kind == "Dolgozat" }
                    .sorted { a, b in (a.date < today) != (b.date < today) ? (b.date < today) : a.date < b.date }
                let upcoming = exams.filter { $0.date >= today }.count
                ToolHero(icon: "book", title: upcoming == 0 ? "Nincs közelgő dolgozat" : "\(upcoming) közelgő dolgozat", subtitle: "Jegyzet, ellenőrzőpontok és tanulási blokkok dolgozatonként.")
                if exams.isEmpty { ToolEmpty(icon: "questionmark.square", text: "Nincs letöltött bejelentett dolgozat. Saját felkészülést a Tanulási tervben is létrehozhatsz.") }
                ForEach(exams) { task in
                    let days = Day(string: task.date).map { Day.today.days(until: $0) }
                    ToolListItem(title: task.subject, subtitle: task.plainText, onClick: { note = model.study.examNotes[taskKey(task)] ?? ""; selected = task },
                                 leading: { DateBadge(date: task.date) },
                                 trailing: {
                                     if days == nil || days! < 0 { StatusChip(text: "Lezajlott", container: c.surfaceContainerHighest, content: c.onSurfaceVariant) }
                                     else if days == 0 { StatusChip(text: "Ma", container: c.errorContainer, content: c.onErrorContainer) }
                                     else { StatusChip(text: "\(days!) nap") }
                                 }, supporting: { EmptyView() }, hasTrailing: true)
                }
            }
        }
    }
}

// MARK: Widgets

struct WidgetSettings: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    var body: some View {
        let c = theme.palette
        ToolPage {
            ToolHero(icon: "square.grid.2x2", title: "Grafit a kezdőképernyőn",
                     subtitle: "Tartsd nyomva a kezdőképernyőt vagy a zárolási képernyőt, koppints a + gombra, majd keresd meg a Grafitot.")
            ToolCard {
                ToolCardTitle(icon: "rectangle.3.group", title: "Elérhető widgetek")
                ForEach([("Mai órarend", "calendar"), ("Következő tanóra", "clock"), ("Feladatok", "doc.plaintext"), ("Jegyek", "star")], id: \.0) { w in
                    HStack(spacing: 0) {
                        ToolIconBadge(icon: w.1)
                        Text(w.0).m3(.bodyLarge).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14)
                    }
                }
                Text("Az iOS nem enged alkalmazásból widgetet kitenni, ezért a widgetszerkesztőből add hozzá őket.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
            }
            ToolCard {
                SettingToggle(title: "Jegyek megjelenítése a widgeten", checked: model.study.widgetGrades) { var s = model.study; s.widgetGrades = $0; model.updateStudy(s) }
                PillButton(text: "Widgetek frissítése", icon: "arrow.clockwise", tonal: true) { model.refreshPersonalIntegrations() }
            }
            ToolNote("A widgetek az aktív fiók helyben mentett adatait mutatják. Hálózati szinkronhoz nyisd meg a Grafitot. Az iOS az időszakos frissítést késleltetheti.")
        }
    }
}
