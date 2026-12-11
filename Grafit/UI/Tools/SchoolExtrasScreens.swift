import SwiftUI

/// Outlined date button that opens a graphical date picker dialog.
struct ExtraDateButton: View {
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let label: String
    let date: Day
    let onChange: (Day) -> Void
    var body: some View {
        let c = theme.palette
        Button {
            dialogs.show { DatePickerDialog(initial: date, onPick: { onChange($0); dialogs.dismiss() }, onDismiss: { dialogs.dismiss() }) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar").font(.system(size: 16))
                VStack(alignment: .leading, spacing: 0) {
                    Text(label).m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                    Text(shortDay(date)).m3(.labelLarge).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(c.primary)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity).overlay(Capsule().stroke(c.outline, lineWidth: 1)).contentShape(Capsule())
        }.buttonStyle(.plain)
    }
}

struct DatePickerDialog: View {
    @State private var value: Date
    let onPick: (Day) -> Void
    let onDismiss: () -> Void
    init(initial: Day, onPick: @escaping (Day) -> Void, onDismiss: @escaping () -> Void) {
        _value = State(initialValue: initial.at(hour: 12))
        self.onPick = onPick; self.onDismiss = onDismiss
    }
    var body: some View {
        M3Dialog(title: "Dátum", confirm: "Kiválasztás", onConfirm: { onPick(Day(value)) }, onDismiss: onDismiss) {
            DatePicker("", selection: $value, displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden()
                .environment(\.locale, SchoolTime.locale).environment(\.timeZone, SchoolTime.zone)
        }
    }
}

// MARK: Timetable changes

struct TimetableChangesScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    var body: some View {
        let c = theme.palette
        let changes = (model.data?.lessonChanges ?? []).sorted { $0.detectedAt > $1.detectedAt }
        ToolPage {
            ToolHero(icon: "arrow.left.arrow.right", title: changes.isEmpty ? "Nincs változás" : "\(changes.count) észlelt változás",
                     subtitle: "Terem, tanár, időpont, elmaradt és új órák a már letöltött napokon.")
            ToolCard {
                SettingToggle(title: "Értesítés az új változásokról", checked: model.extras.changesNotify, subtitle: "A meglévő szinkronok alapján, új lekérés nélkül") { enabled in
                    var e = model.extras; e.changesNotify = enabled; e.notifiedChanges = Set((model.data?.lessonChanges ?? []).map(\.id)); model.updateExtras(e)
                    if enabled {
                        if !model.notificationOptions.enabled { var o = model.notificationOptions; o.enabled = true; o.categories = []; model.configureNotifications(o) }
                        Task { if !(await SchoolNotifications.canNotify()) { _ = await SchoolNotifications.requestPermission() } }
                    }
                }
            }
            if changes.isEmpty { ToolEmpty(icon: "calendar.badge.checkmark", text: "Még nincs észlelt változás. A következő sikeres letöltést a korábban mentett órarendhez hasonlítjuk.") }
            ForEach(changes) { change in
                ToolListItem(title: change.subject, subtitle: change.date,
                             leading: { ToolIconBadge(icon: "arrow.left.arrow.right", container: c.tertiaryContainer, content: c.onTertiaryContainer) },
                             trailing: { SubjectDot(subject: change.subject).padding(.leading, 8) },
                             supporting: {
                                 Text(change.details).m3(.bodyMedium)
                                 Text("Észlelve: " + SchoolTime.format(Date(timeIntervalSince1970: Double(change.detectedAt) / 1000), "MM.dd. HH:mm"))
                                     .m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                             }, hasTrailing: theme.subjectColor(change.subject) != nil)
            }
            ToolNote("Az első letöltés alapállapotot hoz létre. A változásokat az indításkori, kézi vagy kiválasztott heti szinkron észleli.")
        }
    }
}

// MARK: Catch-up

struct CatchUpScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var from = Day.today.adding(days: -7)
    @State private var to = Day.today

    var body: some View {
        let c = theme.palette
        let valid = to >= from && to <= from.adding(days: 30)
        let records = valid ? model.data.map { catchUpItems($0, from: from, to: to, now: .today) } ?? [] : []
        let done = records.filter { model.extras.catchUpDone.contains($0.key) }.count
        ToolPage {
            ToolHero(icon: "clock.arrow.circlepath", title: records.isEmpty ? "Pótlás" : "\(done) / \(records.count) pótolva",
                     subtitle: "A kimaradt tananyag, a határidők és a következő két hét dolgozatai egy helyen.") {
                if !records.isEmpty { M3Progress(value: Double(done) / Double(records.count), track: c.surface.opacity(0.6), height: 8) }
            }
            ToolCard {
                ToolCardTitle(icon: "calendar", title: "Időszak")
                HStack(spacing: 8) {
                    ExtraDateButton(label: "Ettől", date: from) { from = $0 }
                    ExtraDateButton(label: "Eddig", date: to) { to = $0 }
                }
                if !valid { Text("Válassz legfeljebb 31 napos, növekvő időszakot.").m3(.bodySmall).foregroundColor(c.error) }
                HStack(spacing: 8) {
                    PillButton(text: "Kezdő hét", icon: "arrow.down.to.line", enabled: !model.busy && !model.demo, tonal: true) { model.selectDate(from) }
                    if from.monday != to.monday {
                        PillButton(text: "Záró hét", icon: "arrow.down.to.line", enabled: !model.busy && !model.demo, tonal: true) { model.selectDate(to) }
                    }
                }
            }
            if valid && records.isEmpty { ToolEmpty(icon: "checkmark.circle", text: "Nincs mentett tananyag vagy feladat erre az időszakra.") }
            ForEach(records) { item in
                let checked = model.extras.catchUpDone.contains(item.key)
                let planned = model.study.entries.contains { $0.id == "catchup:\(item.key)" }
                ToolCard(onClick: {
                    if let task = item.task { showMessageDetail(task, dialogs) }
                    else if let lesson = item.lesson { showLessonDetail(lesson, tasks: model.data?.tasks ?? [], dialogs: dialogs) }
                }) {
                    HStack(spacing: 8) {
                        Button {
                            var e = model.extras
                            if checked { e.catchUpDone.remove(item.key) } else { e.catchUpDone.insert(item.key) }
                            model.updateExtras(e)
                        } label: {
                            Image(systemName: checked ? "checkmark.square.fill" : "square").font(.system(size: 22))
                                .foregroundColor(checked ? c.primary : c.onSurfaceVariant).frame(width: 40, height: 40)
                        }.buttonStyle(.plain)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(item.title).m3(.titleSmall, .semibold).foregroundColor(c.onSurface)
                            Text(item.date).m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        if let s = item.lesson?.subject ?? item.task?.subject { SubjectDot(subject: s) }
                    }
                    if !item.notes.isBlank { Text(item.notes.strippingHTML).m3(.bodyMedium).lineLimit(4).foregroundColor(c.onSurface) }
                    Button {
                        model.saveEntry(StudyEntry(id: "catchup:\(item.key)", title: String("Pótlás: \(item.title)".prefix(160)),
                                                   subject: item.lesson?.subject ?? item.task?.subject ?? "", date: Day.today.description,
                                                   kind: "study", notes: item.notes.strippingHTML))
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: planned ? "checkmark" : "plus").font(.system(size: 15))
                            Text(planned ? "Tanulási tervhez adva" : "Tanulási tervhez adom").m3(.labelLarge)
                        }
                        .padding(.horizontal, 16).frame(height: 40)
                        .foregroundColor(c.onSecondaryContainer).background(Capsule().fill(c.secondaryContainer))
                    }.buttonStyle(.plain).disabled(planned).opacity(planned ? 0.38 : 1)
                }
            }
            ToolNote("Csak a mentett órák és feladatok látszanak. Hosszabb időszaknál a köztes heteket az Órarendben töltheted le. A pipa a saját pótlásodat követi.")
        }
    }
}

// MARK: Workload

struct WorkloadScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var from = Day.today
    @State private var chosen = Day.today

    private func levelColor(_ score: Int) -> Color {
        let c = theme.palette
        return score >= 16 ? c.errorContainer : score >= 8 ? c.primaryContainer : score > 0 ? c.secondaryContainer : c.surfaceContainerLow
    }

    var body: some View {
        let c = theme.palette
        let days = model.data.map { workload($0, model.study, from: from) } ?? []
        let selected = days.first { $0.date == chosen }
        ToolPage {
            ToolHero(icon: "chart.bar.xaxis", title: "Terheléstérkép", subtitle: "Két hét órái, házi feladatai, dolgozatai és saját tervei egy nézetben. Koppints egy napra a részletekért.")
            PeriodSwitcher(label: "\(shortDay(from)) – \(shortDay(from.adding(days: 13)))",
                           previous: { from = from.adding(days: -14); chosen = from }, next: { from = from.adding(days: 14); chosen = from },
                           today: { from = .today; chosen = from })
            ToolCard {
                ForEach(Array(stride(from: 0, to: days.count, by: 7)), id: \.self) { i in
                    HStack(spacing: 4) {
                        ForEach(days[i..<min(i + 7, days.count)]) { day in
                            Button { chosen = day.date } label: {
                                VStack(spacing: 0) {
                                    Text(day.date.format("EEEEE").uppercased()).m3(.labelSmall)
                                    Text("\(day.date.day)").m3(.titleMedium, .semibold)
                                    Text("\(day.score) p").m3(.labelSmall)
                                }
                                .foregroundColor(c.onSurface).padding(.vertical, 10).frame(maxWidth: .infinity)
                                .background(theme.medium.fill(levelColor(day.score)))
                                .overlay(theme.medium.stroke(chosen == day.date ? c.primary : .clear, lineWidth: 2))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                HStack(spacing: 12) {
                    ForEach([("Könnyű", 1), ("Közepes", 8), ("Sűrű", 16)], id: \.0) { l in
                        HStack(spacing: 4) {
                            Circle().fill(levelColor(l.1)).frame(width: 12, height: 12)
                            Text(l.0).m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                        }
                    }
                }
            }
            if let day = selected {
                ToolCard {
                    HStack {
                        Text(Fmt.capitalized(day.date.format("MMM d., EEEE"))).m3(.titleMedium, .semibold).frame(maxWidth: .infinity, alignment: .leading)
                        StatusChip(text: day.level, container: levelColor(day.score), content: c.onSurface)
                    }
                    HStack {
                        ForEach([("óra", day.lessons), ("házi", day.homework), ("dolgozat", day.tests), ("saját", day.personal)], id: \.0) { v in
                            VStack(spacing: 0) {
                                Text("\(v.1)").m3(.titleLarge, .semibold)
                                Text(v.0).m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                    PillButton(text: "Kijelölt hét betöltése", icon: "arrow.down.to.line", enabled: !model.busy && !model.demo, tonal: true) { model.selectDate(day.date) }
                }
                if day.items.isEmpty { ToolEmpty(icon: "calendar.badge.checkmark", text: "Nincs mentett esemény.") }
                ForEach(day.items) { item in
                    ToolListItem(title: item.title, subtitle: "\(item.kind) · \(item.allDay ? "Egész nap" : SchoolTime.time(item.start))",
                                 onClick: { open(item) },
                                 leading: { ToolIconBadge(icon: item.kind == "Órarend" ? "graduationcap" : item.kind == "Dolgozat" ? "questionmark.square" : item.kind == "Házi feladat" ? "doc.plaintext" : "calendar") },
                                 trailing: { EmptyView() },
                                 supporting: { if !item.notes.isBlank { Text(item.notes.strippingHTML).m3(.bodySmall).lineLimit(2) } })
                }
            }
            ToolNote("1 óra = 1 pont, házi vagy saját terv = 2 pont, dolgozat = 4 pont. 8 ponttól közepes, 16-tól sűrű nap. A hiányzó órarendi adatok miatt az üres nap nem feltétlenül szabadnap.")
        }
    }

    private func open(_ item: CalendarItem) {
        if let entry = model.study.entries.first(where: { "personal:\($0.id)" == item.key }) { showEntryEditor(entry, dialogs: dialogs, model: model, delete: true) }
        else if let task = model.data?.tasks.first(where: { "school:\($0.kind):\(taskKey($0))" == item.key }) { showMessageDetail(task, dialogs) }
        else if let lesson = model.data?.lessons.first(where: { "lesson:\($0.id)" == item.key }) { showLessonDetail(lesson, tasks: model.data?.tasks ?? [], dialogs: dialogs) }
    }
}
