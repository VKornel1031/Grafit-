import Foundation
import Combine
import SwiftUI
import UIKit
import UserNotifications
#if canImport(WebKit)
import WebKit
#endif

/// Serialises related operations without locking independent work (Android OperationState).
@MainActor
final class OperationState: ObservableObject {
    @Published private(set) var busy = false
    @Published private(set) var authenticationRequired = false
    @Published var error: String?

    func launch(_ failure: String, _ action: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true; error = nil; authenticationRequired = false
        Task { @MainActor in
            defer { busy = false }
            do { try await action() }
            catch is CancellationError {}
            catch let e as ApiFailure { authenticationRequired = e.authenticationRequired; error = e.localizedDescription }
            catch let e as InvalidData { error = e.message }
            catch { self.error = failure }
        }
    }
}

/// Port of GrafitViewModel: one source of truth for every screen.
@MainActor
final class AppModel: ObservableObject {
    private let services = SchoolServices.shared
    var api: KretaAPI { services.api }
    private var local: LocalStore { services.local }

    @Published private(set) var data: SchoolData?
    @Published private(set) var signedIn: Bool
    @Published private(set) var demo = false
    @Published private(set) var appearance: Appearance
    @Published private(set) var study = StudyState()
    @Published private(set) var extras = SchoolExtras()
    @Published private(set) var extrasBusy = false
    @Published private(set) var profile = LocalProfile()
    @Published private(set) var notificationOptions: NotificationOptions
    @Published private(set) var savedAccounts: [(key: String, name: String)] = []
    @Published private(set) var date = Day.today
    @Published private(set) var calendars: [CalendarSync.DeviceCalendar] = []
    @Published var toolsMessage: String?
    @Published private(set) var accountChanging = false
    @Published var celebrationBurst = 0
    /// A notification tap can open a tool ("planner", "changes", "excuses").
    @Published var pendingTool: String?

    let sync = OperationState()
    let profileOperation = OperationState()
    let updates = UpdateController()
    private var observers: [Any] = []

    var busy: Bool { sync.busy }
    var error: String? { sync.error }
    var authenticationRequired: Bool { sync.authenticationRequired }
    var profileBusy: Bool { profileOperation.busy || accountChanging || extrasBusy }
    var profileError: String? { profileOperation.error }
    var active: Bool { signedIn || demo }
    var activeAccount: String? { demo ? "demo" : api.profileKey }
    var displayName: String { profile.displayName.ifBlank(data?.student ?? "").ifBlank("Grafit") }

    init() {
        let api = SchoolServices.shared.api
        let local = SchoolServices.shared.local
        signedIn = api.signedIn
        data = api.cached()
        let key = api.profileKey
        appearance = key.flatMap { local.appearance($0) } ?? Appearance.parse(UserDefaults.standard.string(forKey: "appearance.configuration")).resolveCss()
        notificationOptions = key.flatMap { local.notifications($0) } ?? SchoolNotifications.options()
        if let key {
            profile = local.profile(key); study = local.readStudy(key); extras = local.readExtras(key)
        } else {
            extras = local.readExtras("demo")
        }
        // Republish nested operation state so SwiftUI redraws.
        observers = [sync.objectWillChange.sink { [weak self] in self?.objectWillChange.send() },
                     profileOperation.objectWillChange.sink { [weak self] in self?.objectWillChange.send() },
                     updates.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }]
        UserDefaults.standard.set(appearance.json(), forKey: "appearance.configuration")
        Task { savedAccounts = await api.accounts() }
        if signedIn { syncAll() }
        SchoolNotifications.save(notificationOptions)
        updates.check()
    }

    // MARK: Operations

    private func work(_ failure: String = "Nem sikerült csatlakozni. Ellenőrizd a kapcsolatot, és próbáld újra.", _ action: @escaping () async throws -> Void) {
        sync.launch(failure, action)
    }

    private func editProfile(_ failure: String = "Nem sikerült helyben menteni a profilt. Próbáld újra.", _ action: @escaping (String) async throws -> Void) {
        guard !profileBusy, signedIn || demo, let account = activeAccount else { return }
        profileOperation.launch(failure) { try await action(account) }
    }

    private func publisher() -> @Sendable (SchoolData) -> Void {
        let account = api.profileKey
        return { [weak self] snapshot in
            Task { @MainActor in
                guard let self, !self.accountChanging, !self.demo, account == self.api.profileKey else { return }
                self.data = snapshot
            }
        }
    }

    /// Brings background-fetched data into the UI without another network sync.
    func resumeLocalData() {
        guard !busy, !demo, signedIn else { return }
        if let latest = api.cached() { data = latest; refreshPersonalIntegrations() }
    }

    private func showSyncIssues() async {
        LessonLive.update()
        savedAccounts = await api.accounts()
        refreshPersonalIntegrations()
        await notifyTimetableChanges()
        checkNewFives()
        let entries = study.entries.map { entry -> StudyEntry in
            var e = entry
            if e.id.hasPrefix("excuse:") && e.reminder >= 0 && !excuseStillNeeded(data, String(e.id.dropFirst(7))) { e.reminder = -1 }
            return e
        }
        if entries != study.entries { var s = study; s.entries = entries; updateStudy(s) }
        let excuses = extras.excuses.map { r -> ExcuseRecord in
            var c = r; if c.remind && !excuseStillNeeded(data, c.date) { c.remind = false }; return c
        }
        if excuses != extras.excuses { var e = extras; e.excuses = excuses; updateExtras(e) }
        let issues = await api.syncIssues
        if !issues.isEmpty {
            let names = issues.prefix(3).joined(separator: ", ")
            let rest = issues.count > 3 ? " és további \(issues.count - 3)" : ""
            sync.error = "Nem frissült: \(names)\(rest). A mentett adatok megmaradtak. Próbáld újra később."
        }
    }

    private func syncAll() {
        work {
            self.data = try await self.api.load(date: self.date, onProgress: self.publisher())
            await self.showSyncIssues()
        }
    }

    func reload() {
        work {
            guard !self.demo else { return }
            self.data = try await self.api.load(date: self.date, onProgress: self.publisher())
            await self.showSyncIssues()
        }
    }

    /// Awaitable refresh for pull-to-refresh.
    func refresh() async {
        reload()
        try? await Task.sleep(nanoseconds: 200_000_000)
        while busy { try? await Task.sleep(nanoseconds: 150_000_000) }
    }

    func selectDate(_ value: Day) {
        guard !busy else { return }
        date = value
        guard signedIn && !demo else { return }
        work("Nem sikerült betölteni a kiválasztott hetet. A mentett órák továbbra is elérhetők.") {
            self.data = try await self.api.timetableWeek(value)
            await self.notifyTimetableChanges()
        }
    }

    func dismissError() { sync.error = nil }

    // MARK: Accounts

    private func saveActiveLocal() {
        guard let old = activeAccount else { return }
        local.saveAppearance(old, appearance)
        local.saveNotifications(old, notificationOptions)
    }

    private func loadLocalAccount() async {
        guard let key = api.profileKey else { return }
        profile = local.profile(key); study = local.readStudy(key); extras = local.readExtras(key)
        notificationOptions = local.notifications(key) ?? NotificationOptions()
        SchoolNotifications.save(notificationOptions)
        appearance = local.appearance(key) ?? Appearance()
        UserDefaults.standard.set(appearance.json(), forKey: "appearance.configuration")
        data = api.cached()
        savedAccounts = await api.accounts()
    }

    func login(code: String, verifier: String) {
        guard !profileBusy else { return }
        work {
            self.accountChanging = true
            do {
                self.saveActiveLocal()
                try await self.api.login(code: code, verifier: verifier)
                self.signedIn = true; self.demo = false; self.data = nil
                await self.loadLocalAccount()
                UNUserNotificationCenter.current().removeAllDeliveredNotifications()
                SchoolNotifications.schedule()
            } catch { self.accountChanging = false; throw error }
            self.accountChanging = false
            self.data = try await self.api.load(date: self.date, onProgress: self.publisher())
            await self.showSyncIssues()
        }
    }

    func switchAccount(_ key: String) {
        guard !busy, !profileBusy else { return }
        work {
            self.accountChanging = true
            do {
                self.saveActiveLocal()
                try await self.api.switchAccount(key)
                self.demo = false; self.signedIn = true; self.date = .today
                await self.loadLocalAccount()
                UNUserNotificationCenter.current().removeAllDeliveredNotifications()
                SchoolNotifications.schedule()
            } catch { self.accountChanging = false; throw error }
            self.accountChanging = false
            self.refreshPersonalIntegrations()
        }
    }

    func forgetAccount(_ key: String) {
        guard !busy, !profileBusy, key != activeAccount else { return }
        work {
            try await self.api.forgetAccount(key)
            self.savedAccounts = await self.api.accounts()
        }
    }

    func startDemo() {
        guard !busy, !profileBusy else { return }
        demo = true; sync.error = nil; data = SchoolData.demo()
        profile = local.profile("demo"); study = local.readStudy("demo"); extras = local.readExtras("demo")
    }

    func logout() {
        guard !busy, !profileBusy else { return }
        if demo {
            demo = false; data = signedIn ? api.cached() : nil
            if let key = api.profileKey { profile = local.profile(key); study = local.readStudy(key); extras = local.readExtras(key) }
            else { profile = LocalProfile(); study = StudyState(); extras = SchoolExtras() }
            return
        }
        accountChanging = true
        work {
            defer { self.accountChanging = false }
            try await self.api.logout()
            self.demo = false; self.signedIn = false; self.data = nil; self.profile = LocalProfile(); self.date = .today
            SchoolNotifications.schedule()
            LessonLive.update()
            UNUserNotificationCenter.current().removeAllDeliveredNotifications()
            self.savedAccounts = await self.api.accounts()
            self.study = StudyState(); self.extras = SchoolExtras()
            StudyReminders.reschedule(); WidgetBridge.write()
            self.profileOperation.error = nil
            #if canImport(WebKit)
            let store = WKWebsiteDataStore.default()
            let records = await store.dataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes())
            await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: records)
            HTTPCookieStorage.shared.removeCookies(since: .distantPast)
            #endif
        }
    }

    // MARK: Appearance and profile

    func customize(_ value: Appearance) {
        let previous = appearance
        let updated = value.syncCssControls(appearance).resolveCss()
        appearance = updated
        UserDefaults.standard.set(updated.json(), forKey: "appearance.configuration")
        if previous.hideGrades != updated.hideGrades || previous.customCss != updated.customCss { WidgetBridge.write() }
        if let account = activeAccount { local.saveAppearance(account, updated) }
    }

    func saveProfileName(_ name: String) {
        editProfile { account in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count <= 60, !trimmed.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
                throw InvalidData("A név legfeljebb 60 karakter lehet.")
            }
            var updated = self.profile; updated.displayName = trimmed
            self.local.saveProfile(account, updated)
            self.profile = updated
        }
    }

    func updateProfilePhoto(_ imageData: Data?) {
        editProfile("Nem sikerült beolvasni vagy menteni a képet. Válassz egy másik képet.") { account in
            var photo: String? = nil
            if let imageData {
                guard let image = UIImage(data: imageData) else { throw InvalidData("Ez a kép nem olvasható.") }
                photo = Self.squarePhoto(image)
            }
            var updated = self.profile; updated.photo = photo
            self.local.saveProfile(account, updated)
            self.profile = updated
        }
    }

    /// Centre-cropped 512 px JPEG, orientation applied (like ProfileStore.importPhoto).
    static func squarePhoto(_ image: UIImage) -> String? {
        let side = min(image.size.width, image.size.height)
        guard side > 0 else { return nil }
        let target = min(512, side * image.scale)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format).image { _ in
            let scale = target / side
            let w = image.size.width * scale, h = image.size.height * scale
            image.draw(in: CGRect(x: (target - w) / 2, y: (target - h) / 2, width: w, height: h))
        }
        return rendered.jpegData(compressionQuality: 0.86)?.base64EncodedString()
    }

    // MARK: Celebrations

    private func checkNewFives() {
        guard !demo, let grades = data?.grades else { return }
        let (fresh, ids) = GradeCelebrations.newFives(grades, seen: local.seenFives(), today: .today)
        local.saveSeenFives(ids)
        if !fresh.isEmpty && !appearance.hideGrades { celebrate() }
    }
    func celebrate() {
        guard appearance.celebrations else { return }
        celebrationBurst += 1
        if appearance.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }

    // MARK: Notifications

    func configureNotifications(_ options: NotificationOptions) {
        notificationOptions = options
        SchoolNotifications.save(options)
        if let account = activeAccount { local.saveNotifications(account, options) }
    }

    private func notifyTimetableChanges() async {
        guard extras.changesNotify, !demo, notificationOptions.enabled, await SchoolNotifications.canNotify() else { return }
        let all = data?.lessonChanges ?? []
        let pending = all.filter { !extras.notifiedChanges.contains($0.id) }
        guard !pending.isEmpty else { return }
        await SchoolNotifications.postTimetableChanges(pending)
        var e = extras; e.notifiedChanges = Set((all.map(\.id) + Array(extras.notifiedChanges)).prefix(200)); updateExtras(e)
    }

    // MARK: Study tools

    func updateStudy(_ value: StudyState) {
        guard !accountChanging, let account = activeAccount else { return }
        let previous = study
        let changed = previous.entries != value.entries || previous.calendarId != value.calendarId || previous.calendarSync != value.calendarSync ||
            previous.calendarKinds != value.calendarKinds || previous.widgetGrades != value.widgetGrades
        study = value
        local.saveStudy(account, value)
        if changed { refreshPersonalIntegrations() }
    }

    func saveEntry(_ entry: StudyEntry) {
        guard !entry.title.isBlank, entry.title.count <= 160, Day(string: entry.date) != nil else { return }
        var s = study; s.entries = s.entries.filter { $0.id != entry.id } + [entry]; updateStudy(s)
    }
    func deleteEntry(_ id: String) { var s = study; s.entries.removeAll { $0.id == id }; updateStudy(s) }
    func toggleEntry(_ id: String) {
        var s = study; s.entries = s.entries.map { var e = $0; if e.id == id { e.done.toggle() }; return e }; updateStudy(s)
    }

    func loadCalendars() {
        Task {
            if !CalendarSync.permitted { _ = await CalendarSync.requestAccess() }
            if CalendarSync.permitted { calendars = CalendarSync.calendars() }
            else { toolsMessage = "A naptárengedély hiányzik. Engedélyezd az iOS Beállítások › Grafit › Naptárak alatt." }
        }
    }

    func refreshPersonalIntegrations() {
        guard !accountChanging, let account = activeAccount else { return }
        let state = study
        SchoolNotifications.schedule()
        StudyReminders.reschedule()
        WidgetBridge.write()
        guard account != "demo", state.calendarSync, data != nil else { return }
        Task {
            do {
                guard api.profileKey == account else { return }
                let (snapshot, coverage) = api.calendarSnapshot()
                guard let snapshot else { return }
                let complete = await api.syncIssues.isEmpty
                let count = try CalendarSync.sync(account: account, data: snapshot, state: state, replaceSchool: complete, coverage: coverage)
                if activeAccount == account { toolsMessage = "\(count) esemény szinkronizálva a kiválasztott naptárba." }
            } catch let e as InvalidData { toolsMessage = e.message }
            catch { toolsMessage = "A naptárszinkron sikertelen." }
        }
    }

    func removeCalendarExports() {
        guard let account = activeAccount else { return }
        let id = study.calendarId
        var s = study; s.calendarSync = false; updateStudy(s)
        do { try CalendarSync.removeExports(account: account, calendarId: id); toolsMessage = "A Grafit által létrehozott események törölve." }
        catch let e as InvalidData { toolsMessage = e.message }
        catch { toolsMessage = error.localizedDescription }
    }

    // MARK: School extras

    func updateExtras(_ value: SchoolExtras) {
        guard !accountChanging, let account = activeAccount else { return }
        let previous = extras
        extras = value
        local.saveExtras(account, value)
        let keep = Set(value.floors.map(\.attachment) + value.excuses.map(\.attachment))
        for id in previous.floors.map(\.attachment) + previous.excuses.map(\.attachment) where !id.isBlank && !keep.contains(id) {
            services.attachments.remove(account, id)
        }
    }

    func importToolFile(_ fileData: Data, name: String, imported: @escaping (ToolAttachment) -> Void) {
        guard !profileBusy, let account = activeAccount else { return }
        extrasBusy = true
        Task {
            defer { extrasBusy = false }
            do {
                let attachment = try services.attachments.importData(fileData, name: name, account: account)
                if account == activeAccount { imported(attachment) } else { services.attachments.remove(account, attachment.id) }
            } catch let e as InvalidData { toolsMessage = e.message }
            catch { toolsMessage = "A melléklet importálása sikertelen." }
        }
    }

    func importToolFile(url: URL, imported: @escaping (ToolAttachment) -> Void) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size <= AttachmentStore.maxBytes else { throw InvalidData("A fájl legfeljebb 8 MB lehet.") }
            importToolFile(try Data(contentsOf: url), name: url.lastPathComponent, imported: imported)
        } catch let e as InvalidData { toolsMessage = e.message }
        catch { toolsMessage = "A melléklet importálása sikertelen." }
    }

    func discardToolFile(_ id: String) {
        guard let account = activeAccount else { return }
        services.attachments.remove(account, id)
    }

    func attachmentURL(_ id: String, mime: String) -> URL? {
        guard let account = activeAccount else { return nil }
        do { return try services.attachments.export(account, id, mime: mime) }
        catch { toolsMessage = "A melléklet nem nyitható meg."; return nil }
    }
    func attachmentData(_ id: String) -> Data? {
        guard let account = activeAccount else { return nil }
        return try? services.attachments.bytes(account, id)
    }

    func saveExcuse(_ record: ExcuseRecord) {
        guard Day(string: record.date) != nil, record.deadline.isBlank || Day(string: record.deadline) != nil else { return }
        var e = extras; e.excuses = e.excuses.filter { $0.date != record.date } + [record]; updateExtras(e)
        let id = "excuse:\(record.date)"
        if let reminder = excuseReminder(record, data) { saveEntry(reminder) }
        else if study.entries.contains(where: { $0.id == id }) {
            var s = study; s.entries = s.entries.map { var x = $0; if x.id == id { x.reminder = -1 }; return x }; updateStudy(s)
        }
    }
}
