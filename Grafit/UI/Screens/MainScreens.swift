import SwiftUI

// MARK: Shared pieces

struct Heading: View {
    @Environment(\.theme) private var theme
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let subtitle { Text(subtitle).m3(.labelLarge).foregroundColor(theme.palette.primary) }
            Text(title).m3(.headlineMedium, .semibold)
        }.padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionRow: View {
    let title: String
    var action: String? = nil
    var onClick: () -> Void = {}
    var body: some View {
        HStack {
            Text(title).m3(.titleMedium, .semibold).frame(maxWidth: .infinity, alignment: .leading)
            if let action { TextLink(text: action, action: onClick) }
        }.frame(minHeight: 40)
    }
}

struct EmptyText: View {
    @Environment(\.theme) private var theme
    let message: String
    init(_ message: String) { self.message = message }
    var body: some View {
        Text(message).m3(.bodyLarge).foregroundColor(theme.palette.onSurfaceVariant)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 24)
    }
}

struct Metric: View {
    @Environment(\.theme) private var theme
    let label: String
    let value: String
    var body: some View {
        GrafitCard {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 20)).foregroundColor(theme.palette.primary)
                Spacer().frame(height: 14)
                Text(value).m3(.headlineLarge, .medium).lineLimit(1).minimumScaleFactor(0.6)
                Spacer().frame(height: 6)
                Text(label).m3(.labelMedium).foregroundColor(theme.palette.onSurfaceVariant)
            }.padding(20)
        }
    }
}

struct DueBadge: View {
    @Environment(\.theme) private var theme
    let label: String
    var body: some View {
        let p = theme.palette
        let tomorrow = label == "Holnapra"
        HStack(spacing: 4) {
            Image(systemName: "clock").font(.system(size: 12))
            Text(label).m3(.labelMedium, .semibold)
        }
        .padding(.horizontal, 10).padding(.vertical, 4)
        .foregroundColor(tomorrow ? p.onTertiaryContainer : p.onErrorContainer)
        .background(Capsule().fill(tomorrow ? p.tertiaryContainer : p.errorContainer))
    }
}

/// Remembers where a card sits on screen so the detail page can grow out of it.
final class DetailAnchor { var bounds: CGRect = .zero }

extension View {
    func detailAnchor(_ anchor: DetailAnchor) -> some View {
        background(GeometryReader { g in
            Color.clear.onAppear { anchor.bounds = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { anchor.bounds = $0 }
        })
    }
}

// MARK: Rows

struct LessonRow: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @Environment(\.detailOpener) private var opener
    @State private var anchor = DetailAnchor()
    let lesson: Lesson

    var body: some View {
        let p = theme.palette
        let compact = model.appearance.compact
        GrafitCard(onClick: { opener?(.lesson(lesson), anchor.bounds) }) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(SchoolTime.time(lesson.start)).m3(.bodyMedium, .semibold)
                    Text(SchoolTime.time(lesson.end)).m3(.labelSmall).foregroundColor(p.onSurfaceVariant)
                }.frame(width: 56, alignment: .leading)
                Capsule().fill(theme.subjectColor(lesson.subject) ?? p.primary).frame(width: 3, height: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(lesson.subject).m3(.bodyLarge, .medium)
                    Text([lesson.room, lesson.teacher].filter { !$0.isEmpty }.joined(separator: " · ")).m3(.bodySmall).foregroundColor(p.onSurfaceVariant)
                    if lesson.state == "Elmaradt" { Text("Elmaradt").m3(.bodyLarge).foregroundColor(p.error) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14)
                Image(systemName: "chevron.right").foregroundColor(p.onSurface).accessibilityLabel("Óra részletei")
            }.padding(compact ? 12 : 18)
        }.detailAnchor(anchor)
    }
}

struct GradeRow: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @Environment(\.detailOpener) private var opener
    @State private var anchor = DetailAnchor()
    @State private var revealed: Bool
    let grade: Grade

    init(grade: Grade, hidden: Bool) {
        self.grade = grade
        _revealed = State(initialValue: !hidden)
    }

    var body: some View {
        let p = theme.palette
        let compact = model.appearance.compact
        GrafitCard(onClick: {
            if !revealed {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) { revealed = true }
                if GradeCelebrations.isFresh(grade, today: .today) { model.celebrate() }
            } else { opener?(.grade(grade), anchor.bounds) }
        }) {
            HStack(spacing: 0) {
                FlipBadge(grade: grade, revealed: revealed)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        SubjectDot(subject: grade.subject)
                        Text(grade.subject).m3(.bodyLarge, .medium)
                    }
                    Text(grade.topic.ifBlank("Értékelés")).m3(.bodySmall).foregroundColor(p.onSurfaceVariant)
                    Text("\(grade.date) · \(grade.weight)%").m3(.labelSmall).foregroundColor(p.onSurfaceVariant)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 16)
                Image(systemName: "chevron.right").accessibilityLabel(revealed ? "Jegy részletei" : "Jegy felfedése")
            }.padding(compact ? 12 : 18)
        }
        .detailAnchor(anchor)
        .onChange(of: model.appearance.hideGrades) { revealed = !$0 }
    }
}

/// The grade badge turns over like a card when a hidden grade is revealed.
private struct FlipBadge: View {
    @Environment(\.theme) private var theme
    let grade: Grade
    let revealed: Bool
    var body: some View {
        let p = theme.palette
        let badge = revealed ? theme.gradeContainer(grade.number) : p.secondaryContainer
        let accent = revealed ? theme.gradeAccent(grade.number) : nil
        Text(revealed ? grade.value : "•").m3(.titleLarge)
            .foregroundColor(badge.contrast)
            .padding(.horizontal, 17).padding(.vertical, 10)
            .frame(minWidth: 50)
            .background(theme.medium.fill(badge))
            .overlay(accent.map { theme.medium.stroke($0, lineWidth: 2) })
            .rotation3DEffect(.degrees(revealed ? 0 : 180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .scaleEffect(x: revealed ? 1 : -1, y: 1)
    }
}

// MARK: Home

struct HomeScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    @Environment(\.detailOpener) private var opener
    @State private var allTasks = false
    let bottomInset: CGFloat

    var body: some View {
        let p = theme.palette
        let a = model.appearance
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = timeline.date
            let data = model.data
            let today = Day(now)
            let daily = (data?.lessons ?? []).filter { $0.day == today }
            let day = schoolDay(daily, now: now)
            let recent = Array((data?.grades ?? []).sorted { $0.date > $1.date }.prefix(3))
            let tasks = (data?.tasks ?? []).sorted { $0.date > $1.date }
            let shown = allTasks ? tasks : Array(tasks.prefix(3))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        let name = model.profile.displayName.ifBlank(String(model.displayName.split(separator: " ").last ?? ""))
                        Heading(title: "Szia, \(name)!", subtitle: Fmt.capitalized(today.format("MMMM d., EEEE")))
                        Text(data == nil || data!.syncedAt == 0 ? "Első szinkronizálás folyamatban…" :
                                "Frissítve \(SchoolTime.format(Date(timeIntervalSince1970: Double(data!.syncedAt) / 1000), "MM. dd. HH:mm")) · húzd le a frissítéshez")
                            .m3(.bodySmall).foregroundColor(p.onSurfaceVariant)
                    }
                    if a.christmas { ChristmasBanner(today: today) }
                    NowCard(day: day, now: now) { nav.page = .timetable }
                    if a.homeMetrics {
                        HStack(spacing: 8) {
                            Metric(label: "Átlag", value: a.hideGrades ? "••" : Fmt.avg(average(data?.grades ?? [])))
                            Metric(label: "Mai óra", value: "\(day.lessons.count)")
                        }
                    }
                    if a.homeGrades {
                        SectionRow(title: "Legutóbbi jegyek", action: "Összes") { withAnimation { nav.page = .grades } }
                        if recent.isEmpty { EmptyText("Még nincsenek megjeleníthető jegyek.") }
                        ForEach(recent) { GradeRow(grade: $0, hidden: a.hideGrades) }
                    }
                    if a.homeTasks {
                        SectionRow(title: "Teendők és hírek", action: tasks.count > 3 ? (allTasks ? "Kevesebb" : "Mind (\(tasks.count))") : nil) { allTasks.toggle() }
                        if tasks.isEmpty { EmptyText("Nincs megjeleníthető teendő vagy hír.") }
                        ForEach(shown) { task in TaskCard(task: task, today: today) }
                    }
                    if a.homeTimetable {
                        SectionRow(title: "A mai napod", action: "Órarend") { withAnimation { nav.page = .timetable } }
                        if daily.isEmpty { EmptyText("Erre a napra nincs tanóra.") }
                        ForEach(daily) { LessonRow(lesson: $0) }
                    }
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 20 + bottomInset)
                .opacity(data == nil ? 0 : 1).offset(y: data == nil ? 20 : 0)
                .animation(.timingCurve(0, 0, 0.58, 1, duration: 0.3), value: data == nil)
            }
            .refreshable { await model.refresh() }
        }
    }
}

private struct NowCard: View {
    @Environment(\.theme) private var theme
    let day: SchoolDayInfo
    let now: Date
    let open: () -> Void
    var body: some View {
        let p = theme.palette
        let next = day.next
        GrafitCard(color: p.primaryContainer, onClick: open) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "clock").font(.system(size: 16))
                    Text({
                        switch day.status {
                        case .ongoing: return "MOST TART"
                        case .upcoming: return "KÖVETKEZŐ ÓRA"
                        case .finished: return "MÁRA VÉGEZTÉL"
                        case .noClasses: return "SZABAD NAP"
                        }
                    }()).m3(.labelMedium)
                }
                Spacer().frame(height: 20)
                Text(next?.subject ?? (day.status == .noClasses ? "Ma nincsenek óráid." : "Mára nincs több órád.")).m3(.headlineMedium, .medium)
                Spacer().frame(height: 8)
                Text(next.map { "\($0.day) · \(SchoolTime.time($0.start))–\(SchoolTime.time($0.end))" } ??
                     (day.status == .noClasses ? "A letöltött órarend szerint ma nincs tanítás." : "Az összes mai tanórád véget ért. Jó pihenést!")).m3(.bodyLarge)
                if let next {
                    Text([next.room, next.teacher].filter { !$0.isBlank }.joined(separator: " · ")).m3(.bodyMedium).padding(.top, 4)
                    if next.start < now {
                        let total = max(1, next.end.timeIntervalSince(next.start))
                        Spacer().frame(height: 20)
                        M3Progress(value: now.timeIntervalSince(next.start) / total, color: p.primary, track: p.primary.opacity(0.24))
                        Text("\(max(0, Int(next.end.timeIntervalSince(now) / 60))) perc az óra végéig").m3(.labelMedium).padding(.top, 8)
                    }
                }
            }
            .padding(24).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [p.primaryContainer, p.tertiaryContainer.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .foregroundColor(p.onPrimaryContainer)
        }
    }
}

private struct TaskCard: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @Environment(\.detailOpener) private var opener
    @State private var anchor = DetailAnchor()
    let task: SchoolTask
    let today: Day
    var body: some View {
        let p = theme.palette
        GrafitCard(onClick: { opener?(.task(task), anchor.bounds) }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text("\(task.kind) · \(task.date)").m3(.labelMedium).foregroundColor(p.primary).lineLimit(1)
                    if let due = dueLabel(task, today: today),
                       !model.study.entries.contains(where: { $0.examKey == "kreta:" + taskKey(task) && $0.done }) {
                        DueBadge(label: due)
                    }
                }
                Text(task.subject).m3(.titleMedium).padding(.vertical, 8)
                Text(task.plainText).m3(.bodyMedium).lineLimit(3)
                Text("Részletek megnyitása").m3(.labelMedium).foregroundColor(p.primary).padding(.top, 8)
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }.detailAnchor(anchor)
    }
}

// MARK: Timetable

struct TimetableScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @State private var direction: CGFloat = 1
    let bottomInset: CGFloat

    var body: some View {
        let p = theme.palette
        let date = model.date
        let monday = date.monday
        let lessonDays = Set((model.data?.lessons ?? []).map(\.day))
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Órarend", subtitle: date.format("yyyy. MMMM"))
            HStack(spacing: 0) {
                IconButtonM3(icon: "chevron.left", label: "Előző hét", enabled: !model.busy) { go(date.adding(days: -7)) }
                Button { go(.today) } label: {
                    Text(date == .today ? "Ma" : date.format("MMM d., EEEE")).m3(.labelLarge).foregroundColor(p.primary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }.buttonStyle(.plain).disabled(model.busy)
                IconButtonM3(icon: "chevron.right", label: "Következő hét", enabled: !model.busy) { go(date.adding(days: 7)) }
            }
            HStack(spacing: 4) {
                // Weekends only take room when they have lessons or are the selected day.
                ForEach((0..<7).map { monday.adding(days: $0) }.filter { $0.weekday <= 5 || $0 == date || lessonDays.contains($0) }, id: \.self) { day in
                    let selected = day == date
                    Button { if !model.busy { go(day) } } label: {
                        VStack(spacing: 8) {
                            Text(String(day.format("EEEEE")).uppercased()).m3(.labelSmall)
                            Text("\(day.day)").m3(.bodyLarge, .semibold)
                        }
                        .padding(.vertical, 14).frame(maxWidth: .infinity)
                        .foregroundColor(selected ? p.onPrimaryContainer : p.onSurface)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(selected ? p.primaryContainer : p.surface))
                    }.buttonStyle(.plain)
                }
            }
            Spacer().frame(height: 16)
            ScrollView {
                let shown = (model.data?.lessons ?? []).filter { $0.day == date }
                LazyVStack(spacing: 10) {
                    if !shown.contains(where: { $0.hasSubject && $0.state != "Elmaradt" }) {
                        EmptyText("Ezen a napon nincsenek tanóráid a letöltött órarend szerint.")
                    }
                    ForEach(shown) { LessonRow(lesson: $0) }
                }
                .padding(.bottom, 20 + bottomInset)
                .id(date)
                .transition(.asymmetric(insertion: .move(edge: direction > 0 ? .trailing : .leading), removal: .move(edge: direction > 0 ? .leading : .trailing)))
            }
            .animation(.timingCurve(0.42, 0, 0.58, 1, duration: 0.3), value: date)
            .refreshable { await model.refresh() }
        }
        .padding(.horizontal, 20)
    }

    private func go(_ day: Day) {
        direction = day > model.date ? 1 : -1
        model.selectDate(day)
    }
}

// MARK: Grades

struct GradesScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    let bottomInset: CGFloat

    var body: some View {
        let p = theme.palette
        let subjects = (model.data?.gradeSummaries() ?? []).sorted { $0.name.compare($1.name, locale: SchoolTime.locale) == .orderedAscending }
        let yearly = annualAverageOfSubjects(subjects).map(roundedGradeAverage)
        let scholarship = technikumScholarshipEstimate(yearly)
        let hidden = model.appearance.hideGrades
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Heading(title: "Jegyeid", subtitle: "Tantárgyak és átlagok")
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 12) {
                        SummaryWidget(label: "Éves átlag", value: hidden ? "••" : Fmt.avg(yearly), description: "Tantárgyi átlagok átlaga", icon: "chart.line.uptrend.xyaxis")
                        SummaryWidget(label: "Becsült ösztöndíj", value: hidden ? "••" : scholarship.map(Fmt.ft) ?? "—",
                                      description: "havonta, a mostani átlagod alapján", icon: "wallet.pass")
                    }.fixedSize(horizontal: false, vertical: true)
                    TextLink(text: "Hogyan számoljuk?", icon: "info.circle") { scholarshipInfo() }
                }
                GrafitCard(onClick: { nav.simulatorSubject = nil; nav.simulator = true }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mi lenne, ha?").m3(.titleMedium)
                            Text("Próbajegyek, célátlag és ösztöndíj").m3(.bodySmall)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                    }.padding(20)
                }
                if subjects.isEmpty { EmptyText("Még nincsenek tantárgyak vagy jegyek.") }
                ForEach(subjects, id: \.name) { summary in
                    GrafitCard(onClick: { nav.subject = summary.name }) {
                        HStack(spacing: 12) {
                            Text(summary.name).m3(.bodyLarge, .medium).frame(maxWidth: .infinity, alignment: .leading)
                            Text(hidden ? "••" : Fmt.avgRounded(average(summary.grades))).m3(.titleLarge, .semibold).foregroundColor(p.primary)
                            Image(systemName: "chevron.right").accessibilityLabel("Tantárgy megnyitása")
                        }.padding(model.appearance.compact ? 12 : 18)
                    }
                }
            }
            .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 20 + bottomInset)
        }
        .refreshable { await model.refresh() }
    }

    private func scholarshipInfo() {
        dialogs.show {
            M3Dialog(title: "Átlag és ösztöndíj", confirm: "Rendben", dismissLabel: "Szabályok · SZFSZC",
                     onConfirm: { dialogs.dismiss() },
                     onDismiss: { openURL(URL(string: "https://szfszc.hu/kepzesek/osztondijak")!) }) {
                Text("Az éves átlag az elérhető, súlyozott tantárgyi átlagok számtani átlaga, nem a bizonyítvány átlaga. " +
                     "Az ösztöndíj a jelenlegi átlag alapján becsült összeg a technikumi szakirányú oktatásra. " +
                     "A hivatalos összeg az előző tanév év végi osztályzataitól és a jogosultságtól függ. " +
                     "Ágazati alapoktatásban jogosultság esetén havi 8 000 Ft jár. " +
                     "Hiányzó vagy 2,00 alatti átlagnál nem adunk becslést.").m3(.bodyMedium)
            }
        }
    }
}

private struct SummaryWidget: View {
    @Environment(\.theme) private var theme
    let label: String, value: String, description: String, icon: String
    var body: some View {
        GrafitCard {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 20)).foregroundColor(theme.palette.primary)
                Text(label).m3(.labelMedium).foregroundColor(theme.palette.onSurfaceVariant)
                Spacer(minLength: 0)
                Text(value).m3(.titleLarge, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                Text(description).m3(.bodySmall).foregroundColor(theme.palette.onSurfaceVariant)
            }.padding(16).frame(maxHeight: .infinity, alignment: .topLeading)
        }.frame(maxHeight: .infinity)
    }
}

// MARK: Absences

struct AbsencesScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    let bottomInset: CGFloat
    var body: some View {
        let p = theme.palette
        let all = model.data?.absences ?? []
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Heading(title: "Hiányzások")
                HStack(spacing: 12) {
                    Metric(label: "Igazolt", value: "\(all.filter { $0.state == "Igazolt" }.count)")
                    Metric(label: "Igazolatlan", value: "\(all.filter { $0.state == "Igazolatlan" }.count)")
                }
                if all.isEmpty { EmptyText("Nincsenek hiányzások.") }
                ForEach(Array(all.sorted { $0.date > $1.date }.enumerated()), id: \.offset) { _, absence in
                    GrafitCard {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(absence.subject).m3(.bodyLarge, .semibold)
                            Text("\(absence.date) · \(absence.state == "Igazolando" ? "Igazolásra vár" : absence.state.ifBlank("Ismeretlen állapot"))")
                                .m3(.bodyLarge).foregroundColor(absence.state == "Igazolatlan" ? p.error : p.onSurfaceVariant)
                            if absence.minutes > 0 { Text("\(absence.minutes) perc késés").m3(.bodyLarge) }
                        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 20 + bottomInset)
        }
        .refreshable { await model.refresh() }
    }
}

// MARK: Detail dialogs (fallbacks used by lists inside detail pages)

struct TaskDetailsText: View {
    @Environment(\.theme) private var theme
    let task: SchoolTask
    var body: some View {
        let p = theme.palette
        VStack(alignment: .leading, spacing: 4) {
            Text(task.kind).m3(.labelLarge).foregroundColor(p.primary)
            if !task.date.isBlank { Text("\(task.kind == "Házi feladat" ? "Határidő" : "Dátum"): \(task.date)").m3(.bodySmall) }
            if !task.assignedDate.isBlank { Text("Feladva: \(task.assignedDate)").m3(.bodySmall) }
            if !task.teacher.isBlank { Text("\(["Faliújság", "Feljegyzés"].contains(task.kind) ? "Készítette" : "Tanár"): \(task.teacher)").m3(.bodySmall) }
            Text(task.plainText.trimmingCharacters(in: .whitespacesAndNewlines).ifBlank("Nincs megadott szöveg.")).m3(.bodyMedium).textSelection(.enabled)
        }
    }
}

func showMessageDetail(_ task: SchoolTask, _ dialogs: DialogCenter) {
    dialogs.show {
        M3Dialog(title: task.subject.ifBlank(task.kind), confirm: "Bezárás", dismissLabel: nil, onConfirm: { dialogs.dismiss() }, maxHeight: 440) {
            TaskDetailsText(task: task)
        }
    }
}
