import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct HTTPResult { let status: Int; let body: String; let retryAfter: String? }

/// Native port of Firka's token recovery, dataset sync, home refresh and range reconciliation.
actor KretaAPI {
    nonisolated let store: StringStore
    nonisolated let archiveStore: StringStore
    nonisolated let cache: SchoolCache
    private let http: URLSession
    private let userAgent: String
    private var refreshing: Task<JSON, Error>?
    private(set) var syncIssues: [String] = []
    private var currentIssues: [String] = []
    /// Called with fresh grades / homework / tests / logged lessons (for notifications).
    private var onCollectionUpdated: (@Sendable (String, [JSON]) -> Void)?
    func setCollectionObserver(_ observer: (@Sendable (String, [JSON]) -> Void)?) { onCollectionUpdated = observer }

    init(store: StringStore = SecureStore("grafit_private"), archive: StringStore = SecureStore("grafit_accounts"),
         device: String = "iPhone", systemVersion: String = "17.0") {
        self.store = store
        self.archiveStore = archive
        self.cache = SchoolCache(store)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.httpCookieStorage = nil
        self.http = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        self.userAgent = "hu.ekreta.student/5.15.0/\(device)/\(systemVersion)/34"
    }

    nonisolated var signedIn: Bool { store.read("session") != nil }
    nonisolated var profileKey: String? {
        guard let raw = store.read("session"), let s = JSONText.parseObject(raw) else { return nil }
        return s.text("profile_key").nilIfBlank ?? (try? OAuth.accountKey(s.text("id_token")))
    }
    nonisolated func cached() -> SchoolData? { cache.read() }

    // MARK: HTTP

    private func send(_ request: URLRequest) async throws -> HTTPResult {
        try await withCheckedThrowingContinuation { continuation in
            http.dataTask(with: request) { data, response, error in
                if let error { continuation.resume(throwing: error); return }
                let r = response as? HTTPURLResponse
                continuation.resume(returning: HTTPResult(status: r?.statusCode ?? 0,
                                                          body: String(decoding: data ?? Data(), as: UTF8.self),
                                                          retryAfter: r?.value(forHTTPHeaderField: "Retry-After")))
            }.resume()
        }
    }

    private func token(_ form: [(String, String)]) async throws -> JSON {
        var request = URLRequest(url: URL(string: OAuth.tokenUrl)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.httpBody = Data(OAuth.query(form).utf8)
        let response = try await send(request)
        guard (200...299).contains(response.status) else {
            throw ApiFailure(status: response.status, authenticationRequired: [400, 401].contains(response.status))
        }
        guard let json = JSONText.parseObject(response.body) else { throw InvalidData("Empty token response") }
        return json
    }

    private func pause(_ millis: Int64) async throws { try await Task.sleep(nanoseconds: UInt64(max(0, millis)) * 1_000_000) }

    // MARK: Session

    func login(code: String, verifier: String) async throws {
        var response = try await token([("client_id", OAuth.clientId), ("grant_type", "authorization_code"),
                                        ("code", code), ("code_verifier", verifier), ("redirect_uri", OAuth.redirect)])
        let idToken = response.text("id_token")
        let key = try OAuth.accountKey(idToken)
        response["institute"] = try OAuth.institute(idToken)
        response["profile_key"] = key
        response["expires_at"] = NSNumber(value: Clock.millis() + response.int64("expires_in") * 1000 - 60_000)
        if profileKey != key { rememberAccount(); try store.clear() }
        try store.write("session", JSONText.string(response))
        rememberAccount()
    }

    private func refresh(_ previous: JSON) async throws -> JSON {
        var last: Error?
        for delay: Int64 in [0, 1000, 3000, 5000] {
            if delay > 0 { try await pause(delay) }
            do {
                var response = try await token([("client_id", OAuth.clientId), ("grant_type", "refresh_token"),
                                                ("institute_code", previous.text("institute")),
                                                ("refresh_token", previous.text("refresh_token"))])
                response["institute"] = previous.text("institute")
                response["profile_key"] = try previous.text("profile_key").nilIfBlank ?? OAuth.accountKey(previous.text("id_token"))
                response["expires_at"] = NSNumber(value: Clock.millis() + response.int64("expires_in") * 1000 - 60_000)
                if !response.has("id_token") { response["id_token"] = previous.text("id_token") }
                if !response.has("refresh_token") { response["refresh_token"] = previous.text("refresh_token") }
                try store.write("session", JSONText.string(response))
                return response
            } catch let e as ApiFailure {
                if [400, 401].contains(e.status) { throw e }
                last = e
            } catch let e as URLError { last = e }
        }
        throw last ?? ApiFailure(status: 0)
    }

    /// Concurrent requests share one token refresh.
    private func session(rejected: String? = nil) async throws -> JSON {
        guard let raw = store.read("session"), let current = JSONText.parseObject(raw) else { throw ApiFailure(status: 401) }
        let isRejected = rejected != nil && rejected == current.text("access_token")
        guard isRejected || current.int64("expires_at") <= Clock.millis() + 60_000 else { return current }
        if let running = refreshing { return try await running.value }
        let task = Task { try await self.refresh(current) }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    private func execute(_ credentials: JSON, _ path: String) async throws -> HTTPResult {
        guard let url = URL(string: "https://\(credentials.text("institute")).e-kreta.hu" + path) else { throw InvalidData("Érvénytelen cím.") }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.text("access_token"))", forHTTPHeaderField: "Authorization")
        request.setValue("21ff6c25-d1da-4a68-a811-c881a6057463", forHTTPHeaderField: "apiKey")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return try await send(request)
    }

    private static func retryAfterMillis(_ value: String?) -> Int64 {
        guard let value else { return 0 }
        if let seconds = Int64(value.trimmingCharacters(in: .whitespaces)) { return min(max(seconds, 0), 86_400) * 1000 }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = f.date(from: value) else { return 0 }
        return max(0, Int64(date.timeIntervalSince1970 * 1000) - Clock.millis())
    }

    private func request(_ path: String) async throws -> String {
        var last: Error?
        var retryAfter: Int64 = 0
        for attempt in 0...4 {
            if attempt > 0 { try await pause(max(Int64(1000) << Int64(attempt - 1), retryAfter)) }
            do {
                let credentials = try await session()
                var response = try await execute(credentials, path)
                if response.status == 401 {
                    response = try await execute(try await session(rejected: credentials.text("access_token")), path)
                }
                retryAfter = Self.retryAfterMillis(response.retryAfter)
                guard (200...299).contains(response.status) else { throw ApiFailure(status: response.status) }
                return response.body
            } catch let e as ApiFailure {
                // Long server cooldowns are left to a later refresh, never retried early.
                if retryAfter > 30_000 || (![408, 429].contains(e.status) && e.status < 500) { throw e }
                last = e
            } catch let e as URLError {
                if e.code != .timedOut { throw e }
                last = e
            }
        }
        throw last ?? ApiFailure(status: 0)
    }

    private func collection(_ path: String) async throws -> [JSON] {
        let value = try JSONText.parseAny(try await request(path))
        if let array = value as? [Any] { return array.compactMap { $0 as? JSON } }
        if let object = value as? JSON { return [object] }
        throw InvalidData("Invalid KRÉTA collection")
    }

    private func endpoint(_ name: String, from: Day? = nil, to: Day? = nil) -> String {
        var query: [(String, String)] = []
        if let from { query.append(("datumTol", from.description)) }
        if let to { query.append(("datumIg", to.description)) }
        return "/ellenorzo/v3/sajat/\(name)" + (query.isEmpty ? "" : "?" + OAuth.query(query))
    }

    private func replace(_ key: String, _ name: String, from: Day? = nil, validate: (JSON) throws -> Void = { _ in }) async throws {
        let rows = try await collection(endpoint(name, from: from))
        for row in rows {
            guard !row.isNull("Uid") else { throw InvalidData("Missing Uid") }
            try validate(row)
        }
        try cache.replace(key, rows)
        // Notification delivery must never turn a successful school sync into a failure.
        if ["grades", "homework", "tests"].contains(key) { onCollectionUpdated?(key, rows) }
    }

    private func messages(_ key: String, _ name: String, start: Day) async throws {
        let last = cache.snapshot().int64("messagesSyncedAt")
        let from = last > 0 ? Day(Date(timeIntervalSince1970: Double(last) / 1000)) : start
        let rows = try await collection(endpoint(name, from: from))
        for row in rows where row.isNull("Uid") { throw InvalidData("Missing Uid") }
        try cache.mergeMessages(key, rows)
    }

    private func lessons(_ from: Day, _ to: Day) async throws {
        try cache.replaceLessons(from: from, to: to, rows: try await collection(endpoint("OrarendElemek", from: from, to: to)))
    }

    // MARK: Sync

    private func attempt(_ label: String, _ onProgress: @Sendable (SchoolData) -> Void, _ action: () async throws -> Void) async throws {
        do {
            try await action()
            if let data = cache.read() { onProgress(data) }
        } catch let e as ApiFailure {
            if e.authenticationRequired { throw e }
            currentIssues.append(label)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            currentIssues.append(label)
        }
    }

    private func job(_ label: String, _ onProgress: @escaping @Sendable (SchoolData) -> Void, start: Day, monday: Day, weekEnd: Day) async throws {
        try await attempt(label, onProgress) {
            switch label {
            case "Tantárgyak": try cache.replace("subjects", try await collection("/dktapi/intezmenyek/munkaterek/tanulok"))
            case "Jegyek": try await replace("grades", "Ertekelesek", validate: { _ = Grade.parse($0) })
            case "Házi feladatok": try await replace("homework", "HaziFeladatok", from: start, validate: { _ = SchoolTask.homework($0) })
            case "Dolgozatok": try await replace("tests", "BejelentettSzamonkeresek", validate: { _ = SchoolTask.exam($0) })
            case "Faliújság": try await messages("notices", "FaliujsagElemek", start: start)
            case "Feljegyzések": try await messages("notes", "Feljegyzesek", start: start)
            case "Aktuális órarend": try await lessons(monday, weekEnd)
            default: break
            }
        }
    }

    /// Full sync. Data already saved survives every failed collection.
    func load(date: Day, onProgress: @escaping @Sendable (SchoolData) -> Void = { _ in }) async throws -> SchoolData {
        _ = try await session()
        currentIssues = []
        try await attempt("Tanulói adatlap", onProgress) {
            guard let student = try await collection(endpoint("TanuloAdatlap")).first, !student.isNull("Nev") else {
                throw InvalidData("Empty student response")
            }
            try cache.update { $0["student"] = student }
        }
        try await attempt("Osztályok és csoportok", onProgress) { try await replace("classGroups", "OsztalyCsoportok") }
        let current = Day.today
        let start = SchoolCache.firstSchoolDay(current)
        let monday = current.monday
        let weekEnd = monday.adding(days: 14)
        let labels = ["Tantárgyak", "Jegyek", "Házi feladatok", "Dolgozatok", "Faliújság", "Feljegyzések", "Aktuális órarend"]
        // At most three KRÉTA requests run at once.
        try await withThrowingTaskGroup(of: Void.self) { group in
            var pending = labels.makeIterator()
            for _ in 0..<3 {
                if let label = pending.next() {
                    group.addTask { try await self.job(label, onProgress, start: start, monday: monday, weekEnd: weekEnd) }
                }
            }
            while try await group.next() != nil {
                if let label = pending.next() {
                    group.addTask { try await self.job(label, onProgress, start: start, monday: monday, weekEnd: weekEnd) }
                }
            }
        }
        if !currentIssues.contains(where: { $0 == "Faliújság" || $0 == "Feljegyzések" }) {
            try? cache.update { $0["messagesSyncedAt"] = NSNumber(value: Clock.millis()) }
        }
        // Other weeks are fetched on demand rather than a whole school year at once.
        if date < monday || date >= weekEnd {
            try await attempt("Kiválasztott hét", onProgress) { try await lessons(date.monday, date.monday.adding(days: 7)) }
        }
        try await attempt("Hiányzások", onProgress) { try await replace("absences", "Mulasztasok", validate: { _ = Absence.parse($0) }) }
        let issuesEmpty = currentIssues.isEmpty
        try cache.update { data in
            var seen = Set<String>()
            let teachers: [JSON] = data.objects("lessons").compactMap { lesson in
                let name = lesson.text("TanarNeve")
                if name.isBlank { return nil }
                let row: JSON = ["name": name, "subject": lesson.subject(), "classGroup": lesson.object("OsztalyCsoport")?.text("Uid") ?? NSNull()]
                return seen.insert(JSONText.string(row)).inserted ? row : nil
            }
            data["teachers"] = teachers
            data["lastSyncAttempt"] = NSNumber(value: Clock.millis())
            if issuesEmpty { data["syncedAt"] = NSNumber(value: Clock.millis()) }
        }
        syncIssues = currentIssues.distinct()
        guard let result = cache.read() else { throw InvalidData("No usable school data") }
        onProgress(result)
        return result
    }

    /// A selected week is fetched once; empty holiday weeks are remembered too.
    func timetableWeek(_ date: Day) async throws -> SchoolData {
        let monday = date.monday, end = monday.adding(days: 7)
        if !cache.coversLessons(from: monday, to: end) { try await lessons(monday, end) }
        guard let data = cache.read() else { throw InvalidData("No usable school data") }
        return data
    }

    /// Background checks: notification collections and a bounded eight-day logged-lesson window.
    func checkNotificationUpdates() async throws {
        guard signedIn else { return }
        _ = try await session()
        var failures: [Error] = []
        let today = Day.today
        let jobs: [() async throws -> Void] = [
            { try await self.replace("grades", "Ertekelesek", validate: { _ = Grade.parse($0) }) },
            { try await self.replace("homework", "HaziFeladatok", from: SchoolCache.firstSchoolDay(today), validate: { _ = SchoolTask.homework($0) }) },
            { try await self.replace("tests", "BejelentettSzamonkeresek", validate: { _ = SchoolTask.exam($0) }) },
            {
                let rows = try await self.collection(self.endpoint("OrarendElemek", from: today.adding(days: -7), to: today.adding(days: 1)))
                for row in rows { _ = try Lesson.parse(row) }
                self.onCollectionUpdated?("loggedLessons", rows)
            }
        ]
        for job in jobs {
            try Task.checkCancellation()
            do { try await job() }
            catch let e as ApiFailure { if e.authenticationRequired { throw e }; failures.append(e) }
            catch is CancellationError { throw CancellationError() }
            catch { failures.append(error) }
        }
        if let first = failures.first { throw first }
    }

    nonisolated func calendarSnapshot() -> (SchoolData?, [(Day, Day)]) {
        let raw = cache.snapshot()
        return (SchoolData.parse(raw), SchoolCache.ranges(raw))
    }

    // MARK: Accounts

    private func archive() -> JSON { archiveStore.read("accounts").flatMap(JSONText.parseObject) ?? [:] }

    private func rememberAccount() {
        guard let key = profileKey else { return }
        var accounts = archive()
        var record: JSON = [:]
        for name in ["session", "school", "notification_seen"] { if let v = store.read(name) { record[name] = v } }
        record["name"] = cache.read()?.student ?? String(key.split(separator: ":").first ?? "")
        accounts[key] = record
        try? archiveStore.write("accounts", JSONText.string(accounts))
    }

    func accounts() -> [(key: String, name: String)] {
        rememberAccount()
        return archive().compactMap { key, value in
            guard let record = value as? JSON else { return nil }
            return (key, record.text("name", key))
        }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    func switchAccount(_ key: String) throws {
        rememberAccount()
        guard let record = archive().object(key) else { throw InvalidData("A mentett fiók nem található.") }
        try store.clear()
        for name in ["session", "school", "notification_seen"] {
            if let v = record.text(name).nilIfBlank { try store.write(name, v) }
        }
        syncIssues = []
    }

    func forgetAccount(_ key: String) throws {
        guard key != profileKey else { throw InvalidData("Az aktív fiókból előbb jelentkezz ki.") }
        var accounts = archive(); accounts.removeValue(forKey: key)
        try archiveStore.write("accounts", JSONText.string(accounts))
    }

    func logout() throws {
        var accounts = archive()
        if let key = profileKey { accounts.removeValue(forKey: key) }
        try archiveStore.write("accounts", JSONText.string(accounts))
        try store.clear()
        syncIssues = []
    }
}
