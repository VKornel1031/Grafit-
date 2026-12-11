import SwiftUI

/// What a tapped card opens full screen.
enum DetailTarget {
    case task(SchoolTask), grade(Grade), lesson(Lesson)
}

private struct DetailOpenerKey: EnvironmentKey { static let defaultValue: ((DetailTarget, CGRect) -> Void)? = nil }
private struct DetailInsetsKey: EnvironmentKey { static let defaultValue = EdgeInsets() }
extension EnvironmentValues {
    var detailOpener: ((DetailTarget, CGRect) -> Void)? { get { self[DetailOpenerKey.self] } set { self[DetailOpenerKey.self] = newValue } }
    var detailInsets: EdgeInsets { get { self[DetailInsetsKey.self] } set { self[DetailInsetsKey.self] = newValue } }
}

final class DetailHostState: ObservableObject {
    @Published var target: DetailTarget?
    @Published var origin: CGRect = .zero
    @Published var progress: CGFloat = 0
    @Published var back: CGFloat = 0
}

/// Container transform: the tapped card grows from its own bounds into a full-screen page,
/// and shrinks back on close or on an edge swipe.
struct DetailHost<Content: View>: View {
    @ObservedObject var state: DetailHostState
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ViewBuilder var content: () -> Content

    var body: some View {
        let p = state.progress
        ZStack {
            content()
                .environment(\.detailOpener, { target, origin in open(target, origin) })
                .scaleEffect(1 - 0.06 * p)
            if let target = state.target {
                GeometryReader { g in
                    let full = g.frame(in: .global)
                    let size = g.size
                    let o0 = state.origin.width > 0 ? state.origin.offsetBy(dx: -full.minX, dy: -full.minY)
                        : CGRect(x: size.width * 0.1, y: size.height * 0.4, width: size.width * 0.8, height: size.height * 0.1)
                    let left = o0.minX * (1 - p), top = o0.minY * (1 - p)
                    let width = o0.width + (size.width - o0.width) * p
                    let height = o0.height + (size.height - o0.height) * p
                    ZStack(alignment: .topLeading) {
                        Color.black.opacity(0.32 * p).contentShape(Rectangle()).onTapGesture {}
                        page(target)
                            .environment(\.detailInsets, g.safeAreaInsets)
                            .frame(width: size.width, height: size.height)
                            .opacity(Double(min(max((p - 0.2) / 0.8, 0), 1)))
                            .frame(width: width, height: height, alignment: .topLeading)
                            .background(theme.palette.background)
                            .clipShape(RoundedRectangle(cornerRadius: 24 * (1 - p) + 28 * state.back, style: .continuous))
                            .scaleEffect(1 - 0.1 * state.back)
                            .offset(x: left, y: top)
                    }
                    .gesture(DragGesture(minimumDistance: 12).onChanged { v in
                        guard v.startLocation.x < 28 else { return }
                        state.back = min(1, max(0, v.translation.width / 300))
                    }.onEnded { v in
                        guard v.startLocation.x < 28 else { return }
                        if v.translation.width > 90 { close() } else { withAnimation(.spring()) { state.back = 0 } }
                    })
                }
                .ignoresSafeArea()
            }
        }
    }

    @ViewBuilder private func page(_ target: DetailTarget) -> some View {
        switch target {
        case .task(let task): TaskDetailScreen(task: task, onBack: close)
        case .grade(let grade): GradeDetailScreen(grade: grade, onBack: close,
                                                  onSimulator: { s in close(); nav.simulatorSubject = s; nav.simulator = true },
                                                  onSubject: { s in close(); nav.subject = s })
        case .lesson(let lesson): LessonDetailScreen(lesson: lesson, onBack: close, onSubject: { s in close(); nav.subject = s })
        }
    }

    private func open(_ target: DetailTarget, _ origin: CGRect) {
        state.target = target; state.origin = origin; state.back = 0; state.progress = 0
        if reduced { state.progress = 1; return }
        DispatchQueue.main.async {
            withAnimation(.timingCurve(0.2, 0, 0, 1, duration: 0.45)) { state.progress = 1 }
        }
    }

    private func close() {
        if reduced { state.progress = 0; state.target = nil; state.back = 0; return }
        withAnimation(.timingCurve(0.3, 0, 0.8, 0.15, duration: 0.3)) { state.progress = 0; state.back = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if state.progress == 0 { state.target = nil } }
    }
}

// MARK: Shared layout: floating pill top bar, gradient hero, outlined cards, floating pill action bar.

struct DetailAction { let icon: String; let label: String; let run: () -> Void }

struct DetailScaffold<Content: View>: View {
    @Environment(\.theme) private var theme
    @Environment(\.detailInsets) private var insets
    let title: String
    let onBack: () -> Void
    var action: DetailAction? = nil
    var buttons: [(String, () -> Void)] = []
    @ViewBuilder var content: () -> Content

    var body: some View {
        let c = theme.palette
        ZStack(alignment: .top) {
            c.background
            ScrollView {
                VStack(alignment: .leading, spacing: 14, content: content)
                    .padding(.top, insets.top + 76).padding(.horizontal, 16).padding(.bottom, 120 + insets.bottom)
            }
            HStack(spacing: 0) {
                IconButtonM3(icon: "arrow.left", label: "Vissza", tint: c.onSurface, action: onBack)
                Text(title).m3(.titleMedium, .semibold).frame(maxWidth: .infinity, alignment: .leading)
                if let action { IconButtonM3(icon: action.icon, label: action.label, tint: c.onSurfaceVariant, action: action.run) }
            }
            .padding(.horizontal, 6).frame(height: 56)
            .background(Capsule().fill(c.surfaceContainer).shadow(color: .black.opacity(0.16), radius: 3, y: 1))
            .padding(.horizontal, 12).padding(.top, insets.top + 8)
            if !buttons.isEmpty {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        ForEach(Array(buttons.enumerated()), id: \.offset) { index, button in
                            Button(action: button.1) {
                                Text(button.0).m3(.labelLarge).lineLimit(1).truncationMode(.tail)
                                    .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .foregroundColor(index == 0 ? c.onPrimary : c.onSecondaryContainer)
                                    .background(Capsule().fill(index == 0 ? c.primary : c.secondaryContainer))
                            }.buttonStyle(PressScale())
                        }
                    }
                    .padding(8).frame(height: 68)
                    .background(Capsule().fill(c.surfaceContainer).shadow(color: .black.opacity(0.22), radius: 10, y: 4))
                    .padding(.horizontal, 20).padding(.vertical, 16).padding(.bottom, insets.bottom)
                }
            }
        }
    }
}

struct Hero<Content: View>: View {
    @Environment(\.theme) private var theme
    var colors: [Color]? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        let c = theme.palette
        VStack(alignment: .leading, spacing: 6, content: content)
            .foregroundColor(c.onPrimaryContainer)
            .padding(24).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: colors ?? [c.primaryContainer, c.tertiaryContainer.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(theme.extraLarge)
    }
}

struct DetailCard<Content: View>: View {
    var onClick: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        GrafitCard(onClick: onClick) {
            VStack(alignment: .leading, spacing: 2, content: content).padding(.horizontal, 16).padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct DetailLabel: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.labelMedium).foregroundColor(theme.palette.onSurfaceVariant) }
}

struct DetailSection: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.titleSmall, .semibold).foregroundColor(theme.palette.primary).padding(.leading, 4).padding(.top, 4) }
}

struct InfoTiles: View {
    let items: [(String, String)]
    var columns = 2
    var onClick: [Int: () -> Void] = [:]
    var body: some View {
        let rows = stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }
        VStack(spacing: 14) {
            ForEach(Array(rows.enumerated()), id: \.offset) { r, chunk in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(Array(chunk.enumerated()), id: \.offset) { i, item in
                        DetailCard(onClick: onClick[r * columns + i]) {
                            DetailLabel(item.0)
                            Text(item.1).m3(.titleMedium, .semibold).lineLimit(2)
                        }
                    }
                    ForEach(0..<(columns - chunk.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
            }
        }
    }
}

struct ItemList: View {
    @Environment(\.theme) private var theme
    let rows: [(Color, String, String)]
    var onClick: (Int) -> Void = { _ in }
    var body: some View {
        let c = theme.palette
        GrafitCard {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider2() }
                Button { onClick(index) } label: {
                    HStack(spacing: 12) {
                        Circle().fill(row.0).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(row.1).m3(.bodyLarge).foregroundColor(c.onSurface).multilineTextAlignment(.leading)
                            Text(row.2).m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
    }
}

private func sameSubject(_ a: String, _ aId: String?, _ b: String, _ bId: String?) -> Bool {
    if let aId, let bId { return aId == bId }
    return a == b
}
private func firstLine(_ text: String) -> String { String(text.split(separator: "\n", omittingEmptySubsequences: false).first ?? "") }

func showEntryEditor(_ entry: StudyEntry, dialogs: DialogCenter, model: AppModel, delete: Bool = false) {
    dialogs.show {
        EntryEditor(initial: entry, onDismiss: { dialogs.dismiss() },
                    onSave: { model.saveEntry($0); dialogs.dismiss() },
                    onDelete: { if delete { model.deleteEntry(entry.id) }; dialogs.dismiss() })
    }
}

// MARK: Task

struct TaskDetailScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let task: SchoolTask
    let onBack: () -> Void

    var body: some View {
        let c = theme.palette
        let data = model.data
        let key = "kreta:" + taskKey(task)
        let done = model.study.entries.contains { $0.examKey == key && $0.done }
        let homework = task.kind == "Házi feladat"
        let lesson = (data?.lessons ?? []).first { $0.homeworkId != nil && $0.homeworkId == task.taskId }
            ?? (data?.lessons ?? []).first { sameSubject($0.subject, $0.subjectId, task.subject, task.subjectId) && $0.day.description == String(task.assignedDate.prefix(10)) }
        let todayIso = Day.today.description
        let more = Array((data?.tasks ?? []).filter { $0.id != task.id && !$0.subject.isBlank && sameSubject($0.subject, $0.subjectId, task.subject, task.subjectId) && String($0.date.prefix(10)) >= todayIso }
            .sorted { $0.date < $1.date }.prefix(3))
        let plain = task.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        var buttons: [(String, () -> Void)] = []
        if homework || task.kind == "Dolgozat" {
            buttons.append((done ? "Kész ✓" : "Késznek jelölöm", {
                if var existing = model.study.entries.first(where: { $0.examKey == key }) { existing.done.toggle(); model.saveEntry(existing) }
                else {
                    model.saveEntry(StudyEntry(id: UUID().uuidString, title: String("\(task.kind): \(task.subject)".prefix(160)), subject: task.subject,
                                               date: String(task.date.prefix(10)).ifBlank(Day.today.description), kind: "task", done: true,
                                               notes: String(plain.prefix(12000)), examKey: key))
                }
            }))
            buttons.append(("Tanulási tervbe", {
                showEntryEditor(StudyEntry(id: UUID().uuidString, title: String("\(task.kind): \(task.subject)".prefix(160)), subject: task.subject,
                                           date: Day.today.description, kind: "study", notes: String(plain.prefix(12000)),
                                           examKey: task.kind == "Dolgozat" ? taskKey(task) : ""), dialogs: dialogs, model: model)
            }))
        }
        return DetailScaffold(title: task.kind.ifBlank("Részletek"), onBack: onBack, buttons: buttons) {
            Hero {
                Text(task.kind.uppercased(with: SchoolTime.locale)).m3(.labelMedium, .semibold)
                Text(task.subject.ifBlank(task.kind)).m3(.headlineMedium, .medium)
                if !task.date.isBlank {
                    HStack(spacing: 10) {
                        if homework || task.kind == "Dolgozat", let rel = Fmt.relative(task.date) {
                            Text(rel).m3(.labelLarge).foregroundColor(c.onPrimary).padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(c.primary))
                        }
                        Text(Fmt.pretty(task.date)).m3(.bodyLarge)
                    }
                }
            }
            InfoTiles(items: [task.assignedDate.isBlank ? nil : ("Feladva", Fmt.pretty(task.assignedDate)),
                              task.teacher.isBlank ? nil : (["Faliújság", "Feljegyzés"].contains(task.kind) ? "Készítette" : "Tanár", task.teacher)].compactMap { $0 })
            DetailCard {
                DetailLabel(homework ? "A feladat" : "Részletek")
                Text(plain.ifBlank("Nincs megadott szöveg.")).m3(.bodyLarge).textSelection(.enabled).padding(.top, 6)
            }
            if let lesson {
                DetailCard {
                    DetailLabel("Ezen az órán kaptad")
                    Text("\(lesson.subject) · \(lesson.day.format("MMM d., EEEE")) · \(SchoolTime.time(lesson.start))" + (lesson.room.isBlank ? "" : " · \(lesson.room)"))
                        .m3(.bodyLarge, .medium)
                    if !lesson.topic.isBlank { Text("Tananyag: \(lesson.topic.strippingHTML)").m3(.bodyMedium).foregroundColor(c.onSurfaceVariant) }
                }
            }
            if !more.isEmpty {
                DetailSection("\(task.subject) – még")
                ItemList(rows: more.map { ($0.kind == "Dolgozat" ? c.error : c.primary, String(firstLine($0.plainText).ifBlank($0.kind).prefix(80)), "\($0.kind) · \(Fmt.pretty($0.date))") }) {
                    showMessageDetail(more[$0], dialogs)
                }
            }
        }
    }
}

// MARK: Grade

struct GradeDetailScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @State private var hidden = false
    @State private var rolled: Double = 0
    let grade: Grade
    let onBack: () -> Void
    let onSimulator: (String) -> Void
    let onSubject: (String) -> Void

    var body: some View {
        let c = theme.palette
        let data = model.data
        let subjectGrades = (data?.grades ?? []).filter { sameSubject($0.subject, $0.subjectId, grade.subject, grade.subjectId) }.sorted { $0.date < $1.date }
        let before = average(subjectGrades.filter { $0.id != grade.id }).map(roundedGradeAverage)
        let after = average(subjectGrades).map(roundedGradeAverage)
        let yearBefore = annualAverage((data?.grades ?? []).filter { $0.id != grade.id }).map(roundedGradeAverage)
        let yearAfter = annualAverage(data?.grades ?? []).map(roundedGradeAverage)
        let accent = theme.gradeAccent(grade.number) ?? c.primary
        let chart = Array(subjectGrades.filter { $0.number != nil }.suffix(8))
        let others = Array(subjectGrades.filter { $0.id != grade.id }.sorted { $0.date > $1.date }.prefix(3))
        DetailScaffold(title: "Jegy", onBack: onBack,
                       action: DetailAction(icon: hidden ? "eye" : "eye.slash", label: hidden ? "Jegy mutatása" : "Jegy elrejtése", run: { hidden.toggle() }),
                       buttons: [("Mi lenne, ha?", { onSimulator(grade.subject) }), ("Tantárgy oldala", { onSubject(grade.subject) })]) {
            Hero(colors: [theme.gradeContainer(grade.number), c.primaryContainer.opacity(0.7)]) {
                HStack(spacing: 16) {
                    Text(hidden ? "•" : grade.value).m3(.displaySmall, .semibold).foregroundColor(accent.contrast)
                        .frame(width: 80, height: 80).background(Circle().fill(accent))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(grade.type.ifBlank("Értékelés").uppercased(with: SchoolTime.locale)).m3(.labelMedium, .semibold)
                        Text(grade.subject).m3(.headlineSmall, .medium)
                        if !grade.topic.isBlank { Text(grade.topic).m3(.bodyMedium) }
                    }
                }
            }
            InfoTiles(items: [("Súly", "\(grade.weight)%"), ("Dátum", Fmt.pretty(grade.date))] + (grade.teacher.isBlank ? [] : [("Tanár", grade.teacher)]))
            if !hidden, let after {
                DetailCard {
                    DetailLabel("Ennyit változott a tantárgyi átlagod")
                    HStack(spacing: 10) {
                        Text("\(Fmt.avg(before)) → \(Fmt.avg(rolled))").m3(.headlineSmall, .semibold).monospacedDigit()
                        if let before {
                            let diff = after - before
                            Text(Fmt.signed(diff)).m3(.bodyLarge, .semibold)
                                .foregroundColor(diff >= 0 ? c.onSecondaryContainer : c.onErrorContainer)
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(theme.small.fill(diff >= 0 ? c.secondaryContainer : c.errorContainer))
                        }
                    }
                    if yearAfter != nil { Text("Éves átlag: \(Fmt.avg(yearBefore)) → \(Fmt.avg(yearAfter))").m3(.bodySmall).foregroundColor(c.onSurfaceVariant) }
                }
                .onAppear {
                    rolled = before ?? 0
                    withAnimation(.timingCurve(0.2, 0, 0, 1, duration: 0.9).delay(0.3)) { rolled = after }
                }
            }
            if !hidden && chart.count > 1 {
                DetailCard {
                    DetailLabel("\(grade.subject) jegyek alakulása")
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(chart) { g in
                            GeometryReader { geo in
                                VStack { Spacer(minLength: 0)
                                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(g.id == grade.id ? accent : c.outlineVariant)
                                        .frame(height: geo.size.height * CGFloat(g.number ?? 1) / 5)
                                }
                            }
                        }
                    }.frame(height: 72).padding(.top, 10)
                }
            }
            if !hidden && !others.isEmpty {
                DetailSection("Többi \(grade.subject) jegyed")
                ItemList(rows: others.map { (theme.gradeAccent($0.number) ?? c.primary, $0.topic.ifBlank($0.type.ifBlank("Értékelés")), "\($0.value) · \(Fmt.pretty($0.date)) · \($0.weight)%") })
            }
        }
    }
}

// MARK: Lesson

struct LessonDetailScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    let lesson: Lesson
    let onBack: () -> Void
    let onSubject: (String) -> Void

    private func openRoom() { onBack(); nav.room = lesson.room; nav.openTool("rooms") }

    var body: some View {
        let c = theme.palette
        let data = model.data
        let tasks = data?.tasks ?? []
        let assignments = assignmentsForLesson(lesson, tasks: tasks)
        let linked = assignments.linkedHomework + assignments.dueThatDay
        let todayIso = Day.today.description
        let exams = Array(tasks.filter { $0.kind == "Dolgozat" && sameSubject($0.subject, $0.subjectId, lesson.subject, lesson.subjectId) && String($0.date.prefix(10)) >= todayIso }
            .sorted { $0.date < $1.date }.prefix(2))
        let next = (data?.lessons ?? []).filter { $0.start >= lesson.end && $0.hasSubject }.min { $0.start < $1.start }
        let nextSame = (data?.lessons ?? []).filter { $0.start > lesson.end && sameSubject($0.subject, $0.subjectId, lesson.subject, lesson.subjectId) }.min { $0.start < $1.start }
        let subjectGrades = (data?.grades ?? []).filter { sameSubject($0.subject, $0.subjectId, lesson.subject, lesson.subjectId) }
        let absences = (data?.absences ?? []).filter { $0.subject == lesson.subject }.count
        let items = linked + exams.filter { e in !linked.contains { $0.id == e.id } }
        DetailScaffold(title: "Tanóra", onBack: onBack,
                       action: lesson.room.isBlank ? nil : DetailAction(icon: "mappin.and.ellipse", label: "Terem a térképen", run: openRoom),
                       buttons: [("Tantárgy jegyei", { onSubject(lesson.subject) }), ("Jegyzet az órához", {
                           showEntryEditor(StudyEntry(id: UUID().uuidString, title: String("Jegyzet: \(lesson.subject)".prefix(160)), subject: lesson.subject,
                                                      date: lesson.day.description, kind: "study"), dialogs: dialogs, model: model)
                       })]) {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                let now = timeline.date
                let ongoing = now >= lesson.start && now < lesson.end
                Hero {
                    Text(ongoing ? "MOST TART" : lesson.day.format("MMM d., EEEE").uppercased(with: SchoolTime.locale)).m3(.labelMedium, .semibold)
                    Text(lesson.subject).m3(.headlineMedium, .medium)
                    Text("\(SchoolTime.time(lesson.start))–\(SchoolTime.time(lesson.end))").m3(.bodyLarge)
                    if ongoing {
                        M3Progress(value: now.timeIntervalSince(lesson.start) / max(1, lesson.end.timeIntervalSince(lesson.start))).padding(.top, 8)
                        Text("\(max(0, Int(lesson.end.timeIntervalSince(now) / 60))) perc van hátra" +
                             (next.map { " · következő: \($0.subject)" + ($0.room.isBlank ? "" : ", \($0.room)") } ?? "")).m3(.labelMedium)
                    }
                    if lesson.state == "Elmaradt" { Text("Elmaradt tanóra").m3(.bodyLarge, .semibold).foregroundColor(c.error) }
                }
            }
            InfoTiles(items: [lesson.room.isBlank ? nil : ("Terem · térképen", "\(lesson.room) ›"),
                              lesson.teacher.isBlank ? nil : ("Tanár", lesson.teacher),
                              (lesson.state.isBlank || lesson.state == "Elmaradt") ? nil : ("Állapot", lesson.state)].compactMap { $0 },
                      onClick: lesson.room.isBlank ? [:] : [0: openRoom])
            DetailCard {
                DetailLabel("Tananyag")
                Text(lesson.topic.strippingHTML.trimmingCharacters(in: .whitespacesAndNewlines).ifBlank("Nincs megadott tananyag.")).m3(.bodyLarge).textSelection(.enabled)
            }
            if !items.isEmpty || assignments.missingLinkedHomework {
                DetailSection("Ehhez az órához")
                if assignments.missingLinkedHomework {
                    Text("A KRÉTA feladatot jelöl ehhez az órához, de a részletei még nem töltődtek le.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                }
                if !items.isEmpty {
                    ItemList(rows: items.map { ($0.kind == "Dolgozat" ? c.error : c.primary, String(firstLine($0.plainText).ifBlank($0.kind).prefix(80)), "\($0.kind) · \(Fmt.pretty($0.date))") }) {
                        showMessageDetail(items[$0], dialogs)
                    }
                }
            }
            DetailSection("\(lesson.subject) röviden")
            InfoTiles(items: [("Átlag", model.appearance.hideGrades ? "••" : Fmt.avgRounded(average(subjectGrades))),
                              ("Hiányzás", "\(absences)"),
                              ("Következő", nextSame.map { SchoolTime.format($0.start, "EEE HH:mm") } ?? "—")], columns: 3)
        }
    }
}
