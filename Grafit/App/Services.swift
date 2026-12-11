import Foundation
import SwiftUI
import UserNotifications
import BackgroundTasks
import EventKit
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// One API per process, shared by the UI and background refresh.
final class SchoolServices: @unchecked Sendable {
    static let shared = SchoolServices()
    let api = KretaAPI()
    let local = LocalStore()
    let attachments = AttachmentStore()
    lazy var tracker = NotificationTracker(api.store)

    private init() {
        Task {
            await api.setCollectionObserver { key, rows in
                let options = SchoolNotifications.options()
                let events = SchoolServices.shared.tracker.update(key, rows, options)
                Task { await SchoolNotifications.post(events, options) }
            }
        }
    }
}

// MARK: Notifications

enum SchoolNotifications {
    static let refreshTask = "hu.grafit.refresh"
    private static let defaults = UserDefaults.standard

    static func options() -> NotificationOptions { NotificationOptions.parse(defaults.string(forKey: "notifications.options")) }

    static func save(_ options: NotificationOptions) {
        let previous = Self.options()
        if options.enabled && (!previous.enabled || previous.categories.isEmpty && !options.categories.isEmpty) { SchoolServices.shared.tracker.reset() }
        defaults.set(options.json(), forKey: "notifications.options")
        schedule()
        if options.enabled && !previous.enabled { checkNow() }
        LessonLive.update()
        if !options.enabled { UNUserNotificationCenter.current().removeAllDeliveredNotifications() }
    }

    static func canNotify() async -> Bool {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        return s.authorizationStatus == .authorized || s.authorizationStatus == .provisional || s.authorizationStatus == .ephemeral
    }
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func post(_ events: [SchoolEvent], _ options: NotificationOptions, preview: Bool = false) async {
        let latest = Self.options()
        guard latest.enabled, await canNotify() else { return }
        for event in events where preview || latest.categories.contains(event.kind) {
            let content = UNMutableNotificationContent()
            content.title = renderNotification(options.title(event.kind), event.values)
            content.body = renderNotification(options.message(event.kind), event.values)
            content.sound = .default
            content.threadIdentifier = "school_updates"
            let request = UNNotificationRequest(identifier: "\(event.kind.rawValue):\(event.id)", content: content, trigger: nil)
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    static func postTimetableChanges(_ changes: [LessonChange]) async {
        guard await canNotify(), !changes.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(changes.count) órarendi változás"
        content.body = changes.prefix(5).map { "\($0.date) · \($0.subject)\n\($0.details)" }.joined(separator: "\n\n")
        content.userInfo = ["tool": "changes"]
        content.threadIdentifier = "timetable_changes"
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "timetable_changes", content: content, trigger: nil))
    }

    /// iOS decides when background refresh actually runs (usually every 15 min – a few hours).
    static func schedule() {
        let api = SchoolServices.shared.api
        let o = options()
        let calendar = api.profileKey.map { SchoolServices.shared.local.readStudy($0).calendarSync } ?? false
        guard api.signedIn && ((o.enabled && !o.categories.isEmpty) || calendar || o.liveLesson) else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: refreshTask); return
        }
        let request = BGAppRefreshTaskRequest(identifier: refreshTask)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTask, using: nil) { task in
            schedule()
            let work = Task {
                let ok = await runCheck()
                task.setTaskCompleted(success: ok)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    static func checkNow() { Task { _ = await runCheck() } }

    @discardableResult
    static func runCheck() async -> Bool {
        let api = SchoolServices.shared.api
        guard api.signedIn else { return true }
        BackgroundStatus.attempt()
        do {
            if options().enabled && !options().categories.isEmpty { try await api.checkNotificationUpdates() }
            await Integrations.refreshSaved()
            BackgroundStatus.success()
            return true
        } catch let e as ApiFailure where e.authenticationRequired {
            BackgroundStatus.failure("A KRÉTA-munkamenet lejárt. Jelentkezz be újra."); return false
        } catch {
            BackgroundStatus.failure("Az ellenőrzés nem sikerült. A következő háttérpróba újra megkísérli."); return false
        }
    }
}

/// Diagnostics: timestamps and generic errors only.
enum BackgroundStatus {
    static var lastSuccess: Int64 { Int64(UserDefaults.standard.double(forKey: "bg.success")) }
    static var error: String { UserDefaults.standard.string(forKey: "bg.error") ?? "" }
    static func attempt() { UserDefaults.standard.set(Double(Clock.millis()), forKey: "bg.attempt"); UserDefaults.standard.set("", forKey: "bg.error") }
    static func success() { UserDefaults.standard.set(Double(Clock.millis()), forKey: "bg.success"); UserDefaults.standard.set("", forKey: "bg.error") }
    static func failure(_ m: String) { UserDefaults.standard.set(m, forKey: "bg.error") }
}

// MARK: Live lesson

/// Live Activity (Dynamic Island / Lock Screen) for the ongoing lesson, plus a start-of-lesson
/// notification for each remaining lesson today, so it also works while the app is closed.
enum LessonLive {
    static func update() {
        Task { await render() }
    }

    static func values(_ l: Lesson) -> [String: String] {
        ["tantargy": l.subject, "tanar": l.teacher, "terem": l.room, "tema": l.topic, "veg": SchoolTime.time(l.end)]
    }

    @MainActor
    static func render() async {
        let options = SchoolNotifications.options()
        let api = SchoolServices.shared.api
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("lesson:") }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        let enabled = options.enabled && options.liveLesson && api.signedIn
        let canNotify = await SchoolNotifications.canNotify()
        let lessons = api.cached()?.lessons ?? []
        let now = Date()
        let current = enabled ? ongoingLesson(lessons, now: now) : nil
        #if canImport(ActivityKit)
        if #available(iOS 16.1, *) {
            for activity in Activity<LessonActivityAttributes>.activities where activity.attributes.lessonId != current?.id {
                await activity.end(using: nil, dismissalPolicy: .immediate)
            }
            if let current, options.livePromoted, ActivityAuthorizationInfo().areActivitiesEnabled {
                let state = LessonActivityAttributes.ContentState(
                    title: renderNotification(options.liveTitle, values(current)).ifBlank("Tanóra"),
                    message: renderNotification(options.liveMessage, values(current)),
                    start: current.start, end: current.end, showProgress: options.liveProgress, color: options.liveColor)
                if let existing = Activity<LessonActivityAttributes>.activities.first(where: { $0.attributes.lessonId == current.id }) {
                    await existing.update(using: state)
                } else {
                    _ = try? Activity.request(attributes: LessonActivityAttributes(lessonId: current.id), contentState: state, pushType: nil)
                }
            }
        }
        #endif
        guard enabled, canNotify else { return }
        // Start-of-lesson alerts for the next 24 hours, rendered from the live template.
        for lesson in lessons where lesson.hasSubject && lesson.state != "Elmaradt" && lesson.start > now && lesson.start < now.addingTimeInterval(86_400) {
            let content = UNMutableNotificationContent()
            content.title = renderNotification(options.liveTitle, values(lesson)).ifBlank("Tanóra")
            content.body = [renderNotification(options.liveMessage, values(lesson)), "Vége: \(SchoolTime.time(lesson.end))"].filter { !$0.isBlank }.joined(separator: " · ")
            content.interruptionLevel = .timeSensitive
            content.threadIdentifier = "lesson_countdown"
            let comps = SchoolTime.calendar.dateComponents(in: SchoolTime.zone, from: lesson.start)
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(timeZone: SchoolTime.zone, year: comps.year, month: comps.month,
                                                                                     day: comps.day, hour: comps.hour, minute: comps.minute), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "lesson:\(lesson.id)", content: content, trigger: trigger))
        }
    }
}

func ongoingLesson(_ lessons: [Lesson], now: Date) -> Lesson? {
    lessons.filter { $0.hasSubject && $0.state != "Elmaradt" && $0.start <= now && $0.end > now }.min { $0.end < $1.end }
}
func nextLessonTransition(_ lessons: [Lesson], now: Date) -> Date? {
    lessons.filter { $0.hasSubject && $0.state != "Elmaradt" }.flatMap { [$0.start, $0.end] }.filter { $0 > now }.min()
}

// MARK: Study reminders

enum StudyReminders {
    static func reschedule() {
        Task {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("study:") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard let account = SchoolServices.shared.api.profileKey, await SchoolNotifications.canNotify() else { return }
            for entry in SchoolServices.shared.local.readStudy(account).entries where !entry.done && entry.reminder >= 0 {
                var e = entry; if e.time.isBlank { e.time = "08:00" }
                guard let start = entryStart(e) else { continue }
                let at = start.addingTimeInterval(-Double(entry.reminder) * 60)
                guard at > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = entry.title
                content.body = "\(entry.subject) · \(entry.date) \(entry.time)".trimmingCharacters(in: .whitespaces)
                content.userInfo = ["tool": "planner"]
                content.sound = .default
                let c = SchoolTime.calendar.dateComponents(in: SchoolTime.zone, from: at)
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(timeZone: SchoolTime.zone, year: c.year, month: c.month, day: c.day, hour: c.hour, minute: c.minute), repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "study:\(entry.id)", content: content, trigger: trigger))
            }
        }
    }
}

// MARK: Calendar export (EventKit: iCloud, Google or any calendar account on the device)

enum CalendarSync {
    struct DeviceCalendar: Identifiable, Hashable { let id: String; let name: String; let account: String; let google: Bool }
    static let store = EKEventStore()

    static var permitted: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        if #available(iOS 17.0, *) { return s == .fullAccess || s == .authorized }
        return s == .authorized
    }
    static func requestAccess() async -> Bool {
        if #available(iOS 17.0, *) { return (try? await store.requestFullAccessToEvents()) ?? false }
        return await withCheckedContinuation { c in store.requestAccess(to: .event) { ok, _ in c.resume(returning: ok) } }
    }
    static func calendars() -> [DeviceCalendar] {
        guard permitted else { return [] }
        return store.calendars(for: .event).filter(\.allowsContentModifications).map {
            DeviceCalendar(id: $0.calendarIdentifier, name: $0.title, account: $0.source.title,
                           google: $0.source.title.lowercased().contains("gmail") || $0.source.title.lowercased().contains("google"))
        }.sorted { $0.google && !$1.google }
    }
    private static func prefix(_ account: String) -> String { "grafit://events/\(accountHash(account))/" }

    @discardableResult
    static func sync(account: String, data: SchoolData, state: StudyState, replaceSchool: Bool, coverage: [(Day, Day)]) throws -> Int {
        guard state.calendarSync, !state.calendarId.isEmpty, SchoolServices.shared.api.profileKey == account else { return 0 }
        guard permitted else { throw InvalidData("A naptárengedély hiányzik. Engedélyezd az iOS beállításaiban.") }
        guard let calendar = store.calendar(withIdentifier: state.calendarId), calendar.allowsContentModifications else {
            throw InvalidData("A kiválasztott naptár már nem írható.")
        }
        let start = Day.today.start, end = Day.today.adding(days: 90).start
        let items = calendarItems(data, state).filter { $0.start >= start && $0.start < end && state.calendarKinds.contains($0.kind) }
        let search = store.predicateForEvents(withStart: start.addingTimeInterval(-86_400), end: end, calendars: [calendar])
        var owned: [String: [EKEvent]] = [:]
        for event in store.events(matching: search) {
            if let url = event.url?.absoluteString, url.hasPrefix(prefix(account)) { owned[url, default: []].append(event) }
        }
        var expected = Set<String>()
        for item in items {
            let kind = String(item.key.split(separator: ":").first ?? "")
            let uri = prefix(account) + kind + "/" + accountHash(item.key)
            expected.insert(uri)
            let event = owned[uri]?.first ?? EKEvent(eventStore: store)
            event.calendar = calendar
            event.title = item.title
            event.notes = item.key.hasPrefix("personal:") ? item.notes : item.notes.strippingHTML
            event.isAllDay = item.allDay
            event.startDate = item.start
            event.endDate = item.allDay ? item.end.addingTimeInterval(-1) : item.end
            event.timeZone = item.allDay ? nil : SchoolTime.zone
            event.url = URL(string: uri)
            try store.save(event, span: .thisEvent, commit: false)
            for extra in (owned[uri] ?? []).dropFirst() { try store.remove(extra, span: .thisEvent, commit: false) }
        }
        // Only this account's own exports are ever removed.
        for (uri, events) in owned where !expected.contains(uri) {
            let kind = String(uri.dropFirst(prefix(account).count).split(separator: "/").first ?? "")
            for event in events where canRemoveExport(kind: kind, day: Day(event.startDate), schoolCollectionsComplete: replaceSchool, coverage: coverage) {
                try store.remove(event, span: .thisEvent, commit: false)
            }
        }
        try store.commit()
        return items.count
    }

    static func removeExports(account: String, calendarId: String) throws {
        guard permitted else { throw InvalidData("Naptárengedély szükséges.") }
        guard let calendar = store.calendar(withIdentifier: calendarId) else { return }
        let search = store.predicateForEvents(withStart: Date(timeIntervalSinceNow: -400 * 86_400), end: Date(timeIntervalSinceNow: 400 * 86_400), calendars: [calendar])
        for event in store.events(matching: search) where event.url?.absoluteString.hasPrefix(prefix(account)) == true {
            try store.remove(event, span: .thisEvent, commit: false)
        }
        try store.commit()
    }
}

// MARK: Widgets and other integrations that follow the saved data

enum Integrations {
    /// Widgets, reminders, live lesson and calendar export from the saved data (no network).
    static func refreshSaved() async {
        let services = SchoolServices.shared
        let api = services.api
        WidgetBridge.write()
        StudyReminders.reschedule()
        LessonLive.update()
        SchoolNotifications.schedule()
        guard let account = api.profileKey else { return }
        let state = services.local.readStudy(account)
        let (data, coverage) = api.calendarSnapshot()
        if state.calendarSync, let data, CalendarSync.permitted {
            let complete = await api.syncIssues.isEmpty
            _ = try? CalendarSync.sync(account: account, data: data, state: state, replaceSchool: complete, coverage: coverage)
        }
    }
}

enum WidgetBridge {
    static func write() {
        let services = SchoolServices.shared
        let api = services.api
        let account = api.profileKey
        let data = api.cached()
        let state = account.map { services.local.readStudy($0) } ?? StudyState()
        let appearance = account.flatMap { services.local.appearance($0) } ?? Appearance()
        let today = Day.today
        let lessons = (data?.lessons ?? []).filter { $0.hasSubject && $0.state != "Elmaradt" && $0.day >= today && $0.day < today.adding(days: 8) }
            .map { WidgetSnapshot.LessonRow(subject: $0.subject, room: $0.room, teacher: $0.teacher, start: $0.start, end: $0.end) }
        let tasks = ((data?.tasks ?? []).filter { ["Házi feladat", "Dolgozat"].contains($0.kind) && $0.date >= today.description }
            .map { WidgetSnapshot.Line(date: $0.date, text: "\($0.date) · \($0.subject): \($0.plainText)") } +
            state.entries.filter { !$0.done && $0.date >= today.description }.map { WidgetSnapshot.Line(date: $0.date, text: "\($0.date) · \($0.title)") })
            .sorted { $0.text < $1.text }
        let hidden = !state.widgetGrades || appearance.hideGrades
        let grades = hidden ? [] : (data?.grades ?? []).sorted { $0.date > $1.date }.prefix(4).map { "\($0.subject): \($0.value) · \($0.date)" }
        WidgetSnapshot(signedIn: account != nil && data != nil, primaryHex: ThemeCss.tokens(appearance.customCss)["primary"],
                       lessons: lessons, tasks: Array(tasks.prefix(20)), grades: Array(grades), gradesHidden: hidden, generatedAt: Date()).save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: Update check (GitHub releases)

@MainActor
final class UpdateController: ObservableObject {
    struct Release: Equatable { let version: String; let notes: String; let page: URL }
    @Published private(set) var release: Release?
    @Published private(set) var checking = false
    @Published private(set) var message: String?
    @Published var dismissed = false
    let version = BuildInfo.version

    static func isNewer(_ candidate: String, _ installed: String) -> Bool {
        func parts(_ v: String) -> [Int]? {
            let t = v.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "^v", with: "", options: .regularExpression)
            let p = t.split(separator: ".").map { Int($0) }
            guard (2...3).contains(p.count), p.allSatisfy({ $0 != nil }) else { return nil }
            return p.map { $0! } + (p.count == 2 ? [0] : [])
        }
        guard let a = parts(candidate), let b = parts(installed) else { return false }
        for i in 0..<3 where a[i] != b[i] { return a[i] > b[i] }
        return false
    }
    private static func versionIn(_ text: String) -> String? {
        guard let r = text.range(of: "v?[0-9]+\\.[0-9]+(\\.[0-9]+)?", options: .regularExpression) else { return nil }
        return String(text[r])
    }

    func check(manual: Bool = false) {
        guard !checking else { return }
        checking = true; message = nil
        Task {
            defer { checking = false }
            do {
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/VKornel1031/Grafit-/releases?per_page=100")!)
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("Grafit-iOS-Updater", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 404 { if manual { message = "Nincs nyilvánosan elérhető GitHub-kiadás. A repository és a közzétett Release legyen nyilvános." }; return }
                guard (200...299).contains(status), let list = try JSONSerialization.jsonObject(with: data) as? [JSON] else {
                    throw InvalidData("A GitHub frissítési adatai most nem érhetők el (\(status)).")
                }
                var newest: Release?
                for r in list where !r.bool("draft") && !r.bool("prerelease") {
                    guard let v = Self.versionIn(r.text("tag_name")) ?? Self.versionIn(r.text("name")), Self.isNewer(v, version),
                          let page = URL(string: r.text("html_url")), page.host == "github.com" else { continue }
                    if newest == nil || Self.isNewer(v, newest!.version) { newest = Release(version: v, notes: r.text("body"), page: page) }
                }
                release = newest; dismissed = false
                if manual && newest == nil { message = "Nincs újabb stabil GitHub-kiadás." }
            } catch {
                if manual { message = "A frissítés nem ellenőrizhető. Ellenőrizd a kapcsolatot, és próbáld újra." }
            }
        }
    }
}
