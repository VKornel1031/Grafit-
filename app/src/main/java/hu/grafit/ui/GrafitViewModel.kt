package hu.grafit.ui

import android.app.Application
import android.net.Uri
import androidx.compose.runtime.*
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import hu.grafit.data.*
import hu.grafit.notifications.SchoolNotifications
import hu.grafit.notifications.SchoolServices
import hu.grafit.notifications.LessonLiveNotification
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.LocalDate
import hu.grafit.integrations.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

class GrafitViewModel @JvmOverloads constructor(app: Application, checkUpdatesOnStart: Boolean = true) : AndroidViewModel(app) {
    private val prefs = app.getSharedPreferences("appearance", 0)
    private val api = SchoolServices.api(app)
    var notificationOptions by mutableStateOf(api.profileKey?.let { StudyStore(app).notifications(it) }?.let(NotificationOptions::parse) ?: SchoolNotifications.options(app))
        private set
    fun configureNotifications(options: NotificationOptions) {
        notificationOptions = options
        SchoolNotifications.save(getApplication(), options)
        activeAccount?.let { account -> viewModelScope.launch { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveNotifications(account, options.json()) } } } }
    }
    internal val extrasStore = SchoolExtrasStore(app)
    var extras by mutableStateOf(extrasStore.read(api.profileKey ?: "demo")); private set
    var extrasBusy by mutableStateOf(false); private set
    fun updateExtras(value: SchoolExtras) {
        if (accountChanging) return
        val account = activeAccount ?: return
        val previous = extras
        extras = value
        viewModelScope.launch {
            runCatching { studyWrites.withLock { withContext(Dispatchers.IO) {
                extrasStore.save(account, value)
                val keep = value.floors.map { it.attachment }.toSet() + value.excuses.map { it.attachment }
                (previous.floors.map { it.attachment } + previous.excuses.map { it.attachment }).filter { it.isNotBlank() && it !in keep }.forEach { extrasStore.remove(account, it) }
            } } }.onFailure { toolsMessage = "A helyi mentés sikertelen: ${it.message}" }
        }
    }
    fun importToolFile(uri: Uri, imported: (ToolAttachment) -> Unit) {
        if (profileBusy || accountChanging) return
        val account = activeAccount ?: return
        extrasBusy = true
        viewModelScope.launch {
            try {
                val attachment = withContext(Dispatchers.IO) { extrasStore.import(account, uri) }
                if (account == activeAccount) imported(attachment)
                else withContext(Dispatchers.IO) { extrasStore.remove(account, attachment.id) }
            } catch (e: Exception) { toolsMessage = e.message ?: "A melléklet importálása sikertelen." }
            finally { extrasBusy = false }
        }
    }
    fun discardToolFile(id: String) {
        val account = activeAccount ?: return
        viewModelScope.launch(Dispatchers.IO) { runCatching { extrasStore.remove(account, id) } }
    }
    fun saveExcuse(record: ExcuseRecord) {
        LocalDate.parse(record.date)
        if (record.deadline.isNotBlank()) LocalDate.parse(record.deadline)
        updateExtras(extras.copy(excuses = extras.excuses.filterNot { it.date == record.date } + record))
        val id = "excuse:${record.date}"
        val reminder = excuseReminder(record, data)
        if (reminder != null) saveEntry(reminder)
        else if (study.entries.any { it.id == id }) updateStudy(study.copy(entries = study.entries.map { if (it.id == id) it.copy(reminder = -1) else it }))
    }
    private fun notifyTimetableChanges() {
        if (!extras.changesNotify || demo || !notificationOptions.enabled || !SchoolNotifications.canNotify(getApplication())) return
        val pending = data?.lessonChanges.orEmpty().filter { it.id !in extras.notifiedChanges }
        if (pending.isEmpty()) return
        TimetableAlerts.post(getApplication(), pending)
        updateExtras(extras.copy(notifiedChanges = (data?.lessonChanges.orEmpty().map { it.id } + extras.notifiedChanges.toList()).take(200).toSet()))
    }
    private val studyStore = StudyStore(app)
    private val studyWrites = Mutex()
    var study by mutableStateOf(studyStore.read(api.profileKey ?: "demo")); private set
    var savedAccounts by mutableStateOf(emptyList<Pair<String, String>>()); private set
    val activeAccount: String? get() = if (demo) "demo" else api.profileKey
    var toolsMessage by mutableStateOf<String?>(null); private set
    var calendars by mutableStateOf(emptyList<GoogleCalendarSync.Calendar>()); private set
    fun loadCalendars() { viewModelScope.launch {
        runCatching { withContext(Dispatchers.IO) { GoogleCalendarSync.calendars(getApplication()) } }
            .onSuccess { calendars = it }.onFailure { toolsMessage = it.message }
    } }
    fun updateStudy(value: StudyState) {
        if (accountChanging) return
        val account = activeAccount ?: return
        val previous = study
        val integrationsChanged = previous.entries != value.entries || previous.calendarId != value.calendarId ||
            previous.calendarSync != value.calendarSync || previous.calendarKinds != value.calendarKinds || previous.widgetGrades != value.widgetGrades
        study = value
        viewModelScope.launch {
            runCatching { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.save(account, value) } } }
                .onSuccess { if (integrationsChanged) refreshPersonalIntegrations() }.onFailure { toolsMessage = "A terv mentése sikertelen: ${it.message}" }
        }
    }
    fun saveEntry(entry: StudyEntry) {
        require(entry.title.isNotBlank() && entry.title.length <= 160)
        java.time.LocalDate.parse(entry.date)
        if (entry.time.isNotBlank()) java.time.LocalTime.parse(entry.time)
        updateStudy(study.copy(entries = study.entries.filterNot { it.id == entry.id } + entry))
    }
    fun deleteEntry(id: String) = updateStudy(study.copy(entries = study.entries.filterNot { it.id == id }))
    fun toggleEntry(id: String) = updateStudy(study.copy(entries = study.entries.map { if (it.id == id) it.copy(done = !it.done) else it }))
    fun refreshPersonalIntegrations() {
        if (accountChanging) return
        val account = activeAccount ?: return
        val snapshot = data
        val state = study
        viewModelScope.launch(Dispatchers.IO) {
            runCatching {
                SchoolNotifications.schedule(getApplication())
                StudyReminders.reschedule(getApplication())
                hu.grafit.widgets.GrafitWidget.updateAll(getApplication())
                if (account != "demo" && state.calendarSync && snapshot != null) {
                    val current = synchronized(SchoolServices.accountLock) {
                        if (api.profileKey == account) api.calendarSnapshot() else null
                    }
                    if (current?.first != null) {
                        val count = GoogleCalendarSync.sync(getApplication(), account, current.first!!, api.syncIssues.isEmpty(), current.second)
                        withContext(Dispatchers.Main) { if (activeAccount == account) toolsMessage = "$count esemény szinkronizálva a kiválasztott naptárba." }
                    }
                }
            }.onFailure { withContext(Dispatchers.Main) { toolsMessage = it.message ?: "A naptárszinkron sikertelen." } }
        }
    }
    fun removeCalendarExports() {
        val account = activeAccount ?: return
        val id = study.calendarId
        updateStudy(study.copy(calendarSync = false))
        viewModelScope.launch {
            runCatching { studyWrites.withLock { withContext(Dispatchers.IO) { GoogleCalendarSync.removeExports(getApplication(), account, id) } } }
                .onSuccess { toolsMessage = "A Grafit által létrehozott események törölve." }.onFailure { toolsMessage = it.message }
        }
    }
    fun switchAccount(key: String) {
        if (busy || profileBusy || messageBusy) return
        work {
            accountChanging = true
            try {
                val old = activeAccount
                studyWrites.withLock {
                    withContext(Dispatchers.IO) {
                        if (old != null) {
                            studyStore.saveAppearance(old, appearance.json())
                            studyStore.saveNotifications(old, notificationOptions.json())
                        }
                        api.switchAccount(key)
                    }
                }
                demo = false; signedIn = true; date = today()
                loadLocalAccount()
                getApplication<Application>().getSystemService(android.app.NotificationManager::class.java).cancelAll()
                SchoolNotifications.schedule(getApplication())
            } finally { accountChanging = false }
            refreshPersonalIntegrations()
        }
    }
    fun forgetAccount(key: String) {
        if (busy || profileBusy || key == activeAccount) return
        work { savedAccounts = withContext(Dispatchers.IO) { api.forgetAccount(key); api.accounts() } }
    }
    private suspend fun loadLocalAccount() {
        val key = requireNotNull(api.profileKey)
        val local = withContext(Dispatchers.IO) { Triple(profiles.read(key), studyStore.read(key), studyStore.appearance(key)) }
        profile = local.first; study = local.second
        extras = withContext(Dispatchers.IO) { extrasStore.read(key) }
        studentMode = withContext(Dispatchers.IO) { studyStore.studentMode(key) }
        resetMessages()
        notificationOptions = NotificationOptions.parse(withContext(Dispatchers.IO) { studyStore.notifications(key) })
        SchoolNotifications.save(getApplication(), notificationOptions)
        appearance = local.third?.let { Appearance.parse(org.json.JSONObject(it)).resolveCss() } ?: Appearance()
        prefs.edit().putString("configuration", appearance.json()).putString("appearance_owner", accountHash(key)).apply()
        schoolData = withContext(Dispatchers.IO) { api.cached() }
        savedAccounts = withContext(Dispatchers.IO) { api.accounts() }
    }
    private val profiles = ProfileStore(app)
    var profile by mutableStateOf(api.profileKey?.let(profiles::read) ?: LocalProfile())
        private set
    val displayName: String get() = profile.displayName.ifBlank { data?.student.orEmpty() }.ifBlank { "Grafit" }
    private val profileAccount: String get() = if (demo) "demo" else requireNotNull(api.profileKey)
    var appearance by mutableStateOf(Appearance.parse(runCatching {
        (api.profileKey?.let { studyStore.appearance(it) } ?: prefs.getString("configuration", null))?.let { org.json.JSONObject(it) } ?: org.json.JSONObject(prefs.all)
    }.getOrElse { org.json.JSONObject() }).resolveCss())
        private set
    private var schoolData by mutableStateOf(api.cached())
    internal val originalData: SchoolData? get() = schoolData
    var studentMode by mutableStateOf(api.profileKey?.let(studyStore::studentMode) ?: StudentModeOptions()); private set
    val data: SchoolData? by derivedStateOf { studentMode.project(schoolData) }
    var mailbox by mutableStateOf(api.cachedMailbox()); private set
    var openedMessage by mutableStateOf<KretaMessage?>(null); private set
    var messageRecipients by mutableStateOf(emptyList<MessageRecipient>()); private set
    var messageLimits by mutableStateOf<MessageLimits?>(null); private set
    var messageDraft by mutableStateOf(api.profileKey?.let(studyStore::messageDraft) ?: MessageDraft()); private set
    var messageBusy by mutableStateOf(false); private set
    var messageError by mutableStateOf<String?>(null); private set
    var messageNotice by mutableStateOf<String?>(null); private set
    var messageSendUncertain by mutableStateOf(api.profileKey?.let(studyStore::messageSendPending) == true); private set
    var messageBackHandler: (() -> Unit)? = null
    private var messageGeneration = 0

    fun configureStudentMode(options: StudentModeOptions) {
        if (accountChanging) return
        val account = activeAccount ?: return
        val previous = studentMode
        studentMode = options
        viewModelScope.launch {
            runCatching { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveStudentMode(account, options) } } }
                .onFailure { if (account == activeAccount && studentMode == options) { studentMode = previous; toolsMessage = "A tanuló mód mentése sikertelen." } }
        }
    }
    private fun resetMessages() {
        messageGeneration++
        mailbox = api.cachedMailbox(); openedMessage = null; messageRecipients = emptyList(); messageLimits = null
        messageBusy = false; messageError = null; messageNotice = null; messageSendUncertain = activeAccount?.let(studyStore::messageSendPending) == true
        messageDraft = activeAccount?.let(studyStore::messageDraft) ?: MessageDraft()
    }
    private fun messageWork(action: suspend (String) -> Unit) {
        if (messageBusy || accountChanging || demo || !signedIn) return
        val account = activeAccount ?: return
        val generation = messageGeneration
        messageBusy = true; messageError = null; messageNotice = null
        viewModelScope.launch {
            try { action(account) }
            catch (e: CancellationException) { throw e }
            catch (e: Exception) {
                if (account == activeAccount && generation == messageGeneration) {
                    messageError = when (e) {
                        is MessageSendUncertain -> e.message.also { messageSendUncertain = true }
                        is ApiFailure, is IllegalArgumentException -> e.message
                        else -> "Az üzenetművelet nem sikerült. Ellenőrizd a kapcsolatot, és próbáld újra."
                    }
                }
            } finally { if (generation == messageGeneration) messageBusy = false }
        }
    }
    fun refreshMailbox(clearPending: Boolean = false) = messageWork { account ->
        val rows = withContext(Dispatchers.IO) { api.getMailbox(account) }
        if (clearPending) withContext(Dispatchers.IO) { studyStore.saveMessageSendPending(account, false) }
        if (account == activeAccount) { mailbox = rows; if (clearPending) messageSendUncertain = false }
    }
    fun openMessage(id: String) = messageWork { account ->
        openedMessage = withContext(Dispatchers.IO) { api.cachedMessage(id) ?: api.cachedMailbox().firstOrNull { it.id == id } }
        val message = withContext(Dispatchers.IO) { api.getMessage(account, id) }
        if (account != activeAccount) return@messageWork
        openedMessage = message
        if (!message.sent && !message.read) {
            withContext(Dispatchers.IO) { api.markMessageRead(account, id) }
            if (account == activeAccount) { openedMessage = message.copy(read = true); mailbox = mailbox.map { if (it.id == id) it.copy(read = true) else it } }
        }
    }
    fun closeMessage() { if (!messageBusy) openedMessage = null }
    fun prepareMessageComposer() = messageWork { account ->
        val limits = withContext(Dispatchers.IO) { api.getMessageLimits(account) }
        if (account == activeAccount) messageLimits = limits
        val recipients = withContext(Dispatchers.IO) { api.getMessageRecipients(account) }
        if (account == activeAccount) messageRecipients = recipients
    }
    fun saveMessageDraft(draft: MessageDraft, announce: Boolean = true, saved: () -> Unit = {}) {
        if (accountChanging) return
        val account = activeAccount ?: return
        viewModelScope.launch {
            runCatching { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveMessageDraft(account, draft) } } }
                .onSuccess { if (account == activeAccount) { messageDraft = draft; if (announce) messageNotice = "Piszkozat helyben mentve."; saved() } }
                .onFailure { if (account == activeAccount) messageError = "A piszkozat mentése sikertelen." }
        }
    }
    fun sendMessage(draft: MessageDraft, sent: () -> Unit) {
        if (messageSendUncertain) return
        messageWork { account ->
            studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveMessageDraft(account, draft) } }
            if (account == activeAccount) messageDraft = draft
            studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveMessageSendPending(account, true) } }
            try { withContext(Dispatchers.IO) { api.sendMessage(account, draft) } }
            catch (e: Exception) {
                // A definitive rejection is safe to retry. An interrupted or uncertain send stays pending across app restarts.
                if (e !is MessageSendUncertain && e !is CancellationException) {
                    studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveMessageSendPending(account, false) } }
                }
                throw e
            }
            // Delivery succeeded. A later cache refresh failure must never suggest sending it again.
            val cleared = runCatching { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveMessageDraft(account, MessageDraft()); studyStore.saveMessageSendPending(account, false) } } }.isSuccess
            if (account == activeAccount) {
                messageDraft = MessageDraft(); openedMessage = null; messageNotice = if (cleared) "Az üzenet elküldve." else "Az üzenet elküldve, de a helyi piszkozat törlése sikertelen. Ne küldd el újra."; sent()
                runCatching { withContext(Dispatchers.IO) { api.getMailbox(account) } }.onSuccess { mailbox = it }
            }
        }
    }

    var signedIn by mutableStateOf(api.signedIn); private set
    var demo by mutableStateOf(false); private set
    private val syncOperation = OperationState()
    private val profileOperation = OperationState()
    private var accountChanging by mutableStateOf(false)
    val busy: Boolean get() = syncOperation.busy
    val error: String? get() = syncOperation.error
    val authenticationRequired: Boolean get() = syncOperation.authenticationRequired
    val profileBusy: Boolean get() = profileOperation.busy || accountChanging || extrasBusy
    val profileError: String? get() = profileOperation.error
    internal val updates = UpdateController(app, viewModelScope)
    var date by mutableStateOf(today()); private set
    init { api.profileKey?.let { prefs.edit().putString("configuration", appearance.json()).putString("appearance_owner", accountHash(it)).apply() }; viewModelScope.launch { savedAccounts = withContext(Dispatchers.IO) { api.accounts() } }; if (signedIn) syncAll(); SchoolNotifications.save(app, notificationOptions); if (checkUpdatesOnStart) updates.check() }
    /** Bring background-fetched data into the UI without starting another network sync. */
    fun resumeLocalData() {
        if (busy || demo || !signedIn) return
        val account = api.profileKey
        viewModelScope.launch {
            val latest = withContext(Dispatchers.IO) { api.cached() }
            if (!busy && !demo && signedIn && api.profileKey == account && latest != null) { schoolData = latest; refreshPersonalIntegrations() }
        }
    }
    fun customize(value: Appearance) {
        val previous = appearance
        val updated = value.syncCssControls(appearance).resolveCss()
        appearance = updated
        prefs.edit().putString("configuration", updated.json()).putString("appearance_owner", activeAccount?.let(::accountHash)).apply()
        if (previous.hideGrades != updated.hideGrades || previous.customCss != updated.customCss) viewModelScope.launch(Dispatchers.IO) { hu.grafit.widgets.GrafitWidget.updateAll(getApplication()) }
        activeAccount?.let { account -> viewModelScope.launch { studyWrites.withLock { withContext(Dispatchers.IO) { studyStore.saveAppearance(account, updated.json()) } } } }
    }
    private fun work(failureMessage: String = "Nem sikerült csatlakozni. Ellenőrizd a kapcsolatot, és próbáld újra.", action: suspend () -> Unit) =
        syncOperation.launch(viewModelScope, failureMessage, action)

    private fun editProfile(failureMessage: String = "Nem sikerült helyben menteni a profilt. Próbáld újra.", action: suspend (String) -> Unit) {
        if (profileBusy || (!signedIn && !demo)) return
        profileOperation.launch(viewModelScope, failureMessage) {
            // Capture the account on the main thread before starting any asynchronous file work.
            val account = profileAccount
            action(account)
        }
    }

    fun login(code: String, verifier: String) {
        if (profileBusy || messageBusy) return
        work {
            accountChanging = true
            try {
                val localProfile = studyWrites.withLock {
                    withContext(Dispatchers.IO) {
                        activeAccount?.let { studyStore.saveAppearance(it, appearance.json()); studyStore.saveNotifications(it, notificationOptions.json()) }
                        api.login(code, verifier)
                        profiles.read(requireNotNull(api.profileKey))
                    }
                }
                // Expose the account only after its local profile has been loaded.
                profile = localProfile
                signedIn = true; demo = false; schoolData = null
                loadLocalAccount()
                getApplication<Application>().getSystemService(android.app.NotificationManager::class.java).cancelAll()
                SchoolNotifications.schedule(getApplication())
            } finally {
                accountChanging = false
            }
            schoolData = withContext(Dispatchers.IO) { api.load(date, ::publishSync) }
            showSyncIssues()
        }
    }
    private fun publishSync(snapshot: SchoolData) {
        val account = api.profileKey
        viewModelScope.launch { if (!accountChanging && !demo && account == api.profileKey) schoolData = snapshot }
    }
    private fun showSyncIssues() {
        LessonLiveNotification.requestUpdate(getApplication())
        viewModelScope.launch { savedAccounts = withContext(Dispatchers.IO) { api.accounts() } }
        refreshPersonalIntegrations()
        notifyTimetableChanges()
        val entries = study.entries.map { entry ->
            if (entry.id.startsWith("excuse:") && entry.reminder >= 0 && !excuseStillNeeded(data, entry.id.removePrefix("excuse:"))) entry.copy(reminder = -1) else entry
        }
        if (entries != study.entries) updateStudy(study.copy(entries = entries))
        val excuses = extras.excuses.map { if (it.remind && !excuseStillNeeded(data, it.date)) it.copy(remind = false) else it }
        if (excuses != extras.excuses) updateExtras(extras.copy(excuses = excuses))
        if (api.syncIssues.isNotEmpty()) {
            val names = api.syncIssues.take(3).joinToString(", ")
            val remaining = if (api.syncIssues.size > 3) " és további ${api.syncIssues.size - 3}" else ""
            syncOperation.error = "Nem frissült: $names$remaining. A mentett adatok megmaradtak. Próbáld újra később."
        }
    }
    private fun syncAll() = work {
        schoolData = withContext(Dispatchers.IO) { api.load(date, ::publishSync) }
        showSyncIssues()
    }
    fun reload() = work {
        if (!demo) {
            schoolData = withContext(Dispatchers.IO) { api.refreshHomeFeed(date, ::publishSync) }
            showSyncIssues()
        }
    }
    fun selectDate(value: LocalDate) {
        if (busy) return
        date = value
        if (signedIn && !demo) work("Nem sikerült betölteni a kiválasztott hetet. A mentett órák továbbra is elérhetők.") {
            schoolData = withContext(Dispatchers.IO) { api.getTimetableWeek(value) }
            notifyTimetableChanges()
        }
    }
    fun startDemo() {
        if (busy || profileBusy || messageBusy) return
        demo = true; syncOperation.error = null; schoolData = SchoolData.demo()
        profile = profiles.read("demo")
        study = studyStore.read("demo")
        extras = extrasStore.read("demo")
        studentMode = studyStore.studentMode("demo"); resetMessages()
    }
    fun saveProfileName(name: String) = editProfile { account ->
        val trimmed = name.trim()
        require(trimmed.length <= 60 && trimmed.none { it.isISOControl() }) { "A név legfeljebb 60 karakter lehet." }
        val updated = profile.copy(displayName = trimmed)
        withContext(Dispatchers.IO) { profiles.save(account, updated) }
        profile = updated
    }
    fun updateProfilePhoto(uri: Uri?) = editProfile("Nem sikerült beolvasni vagy menteni a képet. Válassz egy másik képet.") { account ->
        val photo = withContext(Dispatchers.IO) { uri?.let(profiles::importPhoto) }
        val updated = profile.copy(photo = photo)
        withContext(Dispatchers.IO) { profiles.save(account, updated) }
        profile = updated
    }
    fun logout() {
        // A local save must finish before the active account can change.
        if (busy || profileBusy || messageBusy) return
        accountChanging = true
        work {
            try {
                withContext(Dispatchers.IO) { api.logout() }
                demo = false; signedIn = false; schoolData = null; profile = LocalProfile(); date = today()
                SchoolNotifications.schedule(getApplication())
                LessonLiveNotification.requestUpdate(getApplication())
                getApplication<Application>().getSystemService(android.app.NotificationManager::class.java).cancelAll()
                savedAccounts = withContext(Dispatchers.IO) { api.accounts() }
                study = StudyState(); extras = SchoolExtras(); studentMode = StudentModeOptions(); resetMessages()
                withContext(Dispatchers.IO) { StudyReminders.reschedule(getApplication()); hu.grafit.widgets.GrafitWidget.updateAll(getApplication()) }
                profileOperation.error = null
                android.webkit.CookieManager.getInstance().removeAllCookies(null)
                android.webkit.WebStorage.getInstance().deleteAllData()
            } finally {
                accountChanging = false
            }
        }
    }
    fun dismissError() { syncOperation.error = null }
}
