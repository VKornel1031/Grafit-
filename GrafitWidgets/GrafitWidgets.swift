import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit
#endif

// The four Android home-screen widgets (GrafitWidget.kt) and the live lesson Live Activity.

private let schoolZone = TimeZone(identifier: "Europe/Budapest")!
private var schoolCalendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = schoolZone; return c }
private func hhmm(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = schoolZone; return f.string(from: d) }
private func isoDay(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = schoolZone; f.locale = Locale(identifier: "en_US_POSIX"); return f.string(from: d) }

private func color(hex: String?) -> Color? {
    guard var h = hex?.trimmingCharacters(in: .whitespaces), h.hasPrefix("#") else { return nil }
    h.removeFirst()
    if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
    guard h.count == 6, let v = Int(h, radix: 16) else { return nil }
    return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}

enum WidgetMode: Int { case timetable, next, tasks, grades
    var title: String { ["Mai órarend", "Következő tanóra", "Feladatok", "Legutóbbi jegyek"][rawValue] }
    var tool: String { switch self { case .tasks: return "planner"; case .grades: return "stats"; default: return "calendar" } }
}

struct SchoolEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct SchoolProvider: TimelineProvider {
    func placeholder(in context: Context) -> SchoolEntry { SchoolEntry(date: Date(), snapshot: nil) }
    func getSnapshot(in context: Context, completion: @escaping (SchoolEntry) -> Void) {
        completion(SchoolEntry(date: Date(), snapshot: WidgetSnapshot.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SchoolEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let now = Date()
        // Re-render at every lesson start and end (the Android clock alarm), plus midnight.
        var dates = (snapshot?.lessons ?? []).flatMap { [$0.start, $0.end] }.filter { $0 > now }.sorted()
        dates = Array(dates.prefix(30))
        if let midnight = schoolCalendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime) { dates.append(midnight) }
        let entries = [SchoolEntry(date: now, snapshot: snapshot)] + dates.sorted().map { SchoolEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

func widgetBody(_ mode: WidgetMode, _ entry: SchoolEntry) -> String {
    guard let s = entry.snapshot, s.signedIn else { return "Nyisd meg a Grafitot és jelentkezz be." }
    let now = entry.date
    let today = isoDay(now)
    let lessons = s.lessons.filter { isoDay($0.start) == today }.sorted { $0.start < $1.start }
    switch mode {
    case .timetable:
        let text = lessons.map { "\(hhmm($0.start))  \($0.subject) · \($0.room)" }.joined(separator: "\n")
        return text.isEmpty ? "Ma nincsenek letöltött tanórák." : text
    case .next:
        if let l = lessons.first(where: { $0.end > now }) { return "\(l.subject)\n\(hhmm(l.start))–\(hhmm(l.end)) · \(l.room)\n\(l.teacher)" }
        return lessons.isEmpty ? "Erre a napra nincs letöltött tanóra." : "Mára nincs több tanórád."
    case .tasks:
        let text = s.tasks.filter { $0.date >= today }.map(\.text).sorted().prefix(4).joined(separator: "\n")
        return text.isEmpty ? "Nincsenek közelgő feladatok." : text
    case .grades:
        if s.gradesHidden { return "A jegyek rejtve vannak. Engedélyezd az Eszközök → Widgetek menüben." }
        let text = s.grades.prefix(4).joined(separator: "\n")
        return text.isEmpty ? "Nincsenek letöltött jegyek." : text
    }
}

struct GrafitWidgetView: View {
    let mode: WidgetMode
    let entry: SchoolEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        let content = VStack(alignment: .leading, spacing: 0) {
            Text("grafit · \(mode.title)").font(.system(size: 14, weight: .bold))
                .foregroundColor(color(hex: entry.snapshot?.primaryHex) ?? Color(white: 0.8)).lineLimit(1)
            Text(widgetBody(mode, entry)).font(.system(size: 15)).foregroundColor(.white)
                .lineLimit(family == .systemSmall ? 6 : 10).padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Link(destination: URL(string: "grafit://refresh")!) {
                Text("Helyi adatok frissítése ↻").font(.system(size: 12)).foregroundColor(Color(white: 0.8))
            }.padding(.top, 8)
        }
        .widgetURL(URL(string: "grafit://tool/\(mode.tool)"))
        if #available(iOSApplicationExtension 17.0, *) {
            return AnyView(content.containerBackground(Color(red: 0x1B / 255, green: 0x1B / 255, blue: 0x1F / 255), for: .widget))
        } else {
            return AnyView(content.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0x1B / 255, green: 0x1B / 255, blue: 0x1F / 255)))
        }
    }
}

private func makeConfiguration(kind: String, mode: WidgetMode, description: String) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: SchoolProvider()) { GrafitWidgetView(mode: mode, entry: $0) }
        .configurationDisplayName(mode.title)
        .description(description)
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
}

struct TimetableWidget: Widget {
    var body: some WidgetConfiguration { makeConfiguration(kind: "GrafitTimetable", mode: .timetable, description: "A mai tanórák időponttal és teremmel.") }
}
struct NextClassWidget: Widget {
    var body: some WidgetConfiguration { makeConfiguration(kind: "GrafitNextClass", mode: .next, description: "A következő vagy folyamatban lévő tanóra.") }
}
struct HomeworkWidget: Widget {
    var body: some WidgetConfiguration { makeConfiguration(kind: "GrafitHomework", mode: .tasks, description: "Közelgő házi feladatok, dolgozatok és saját teendők.") }
}
struct GradesWidget: Widget {
    var body: some WidgetConfiguration { makeConfiguration(kind: "GrafitGrades", mode: .grades, description: "A legutóbbi jegyek, ha az Eszközök → Widgetek alatt engedélyezted.") }
}

// MARK: Live lesson (Android's live countdown notification)

#if canImport(ActivityKit)
private func liveTint(_ index: Int) -> Color {
    switch index { case 1: return Color(red: 0.32, green: 0.53, blue: 0.95); case 2: return Color(red: 0.25, green: 0.65, blue: 0.4); default: return .white }
}

@available(iOSApplicationExtension 16.1, *)
struct LessonLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LessonActivityAttributes.self) { context in
            let s = context.state
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(s.title).font(.headline).lineLimit(1)
                    Spacer()
                    Text(timerInterval: s.start...s.end, countsDown: true).font(.headline.monospacedDigit())
                        .multilineTextAlignment(.trailing).frame(maxWidth: 90)
                }
                if !s.message.isEmpty { Text(s.message).font(.subheadline).foregroundColor(.secondary).lineLimit(2) }
                if s.showProgress { ProgressView(timerInterval: s.start...s.end, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }.tint(liveTint(s.color)) }
            }
            .padding(16)
            .activityBackgroundTint(Color(red: 0x1B / 255, green: 0x1B / 255, blue: 0x1F / 255))
            .foregroundColor(.white)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(s.title).font(.headline).lineLimit(1) }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: s.start...s.end, countsDown: true).font(.headline.monospacedDigit()).frame(maxWidth: 80)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        if !s.message.isEmpty { Text(s.message).font(.subheadline).lineLimit(2) }
                        if s.showProgress { ProgressView(timerInterval: s.start...s.end, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }.tint(liveTint(s.color)) }
                    }
                }
            } compactLeading: {
                Image(systemName: "book.closed.fill").foregroundColor(liveTint(s.color))
            } compactTrailing: {
                Text(timerInterval: s.start...s.end, countsDown: true).monospacedDigit().frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "book.closed.fill").foregroundColor(liveTint(s.color))
            }
            .widgetURL(URL(string: "grafit://tool/calendar"))
        }
    }
}
#endif

@main
struct GrafitWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        TimetableWidget()
        NextClassWidget()
        HomeworkWidget()
        GradesWidget()
        #if canImport(ActivityKit)
        LessonLiveActivity()   // the extension's deployment target is iOS 16.1
        #endif
    }
}
