package hu.grafit.ui

import android.app.Application
import android.content.Intent
import android.content.pm.PackageInfo
import androidx.compose.runtime.*
import hu.grafit.data.*
import hu.grafit.integrations.InstallEvent
import hu.grafit.integrations.UpdateInstaller
import kotlinx.coroutines.*
import java.io.File

/** Where the in-app update currently is. */
internal sealed interface UpdatePhase {
    data object Idle : UpdatePhase
    data class Downloading(val done: Long, val total: Long) : UpdatePhase
    data object Verifying : UpdatePhase
    /** Downloaded; Android's "Install unknown apps" switch is off for Grafit. */
    data object NeedsPermission : UpdatePhase
    data object Installing : UpdatePhase
    /** Android's confirmation screen is open, or can be reopened with [confirm]. */
    data class Confirming(val confirm: Intent) : UpdatePhase
    data class Failed(val message: String) : UpdatePhase
}

internal class UpdateController(private val app: Application, private val scope: CoroutineScope) {
    private val service = AppUpdates()
    private val downloader = ApkDownloader()
    private val folder get() = File(app.cacheDir, "updates")
    private var job: Job? = null
    private var downloaded: File? = null
    var release by mutableStateOf<AppRelease?>(null); private set
    var checking by mutableStateOf(false); private set
    var message by mutableStateOf<String?>(null); private set
    var error by mutableStateOf<String?>(null); private set
    var dismissed by mutableStateOf(false); private set
    var phase by mutableStateOf<UpdatePhase>(UpdatePhase.Idle); private set
    val version: String by lazy { installedInfo().versionName ?: "0.0.0" }
    /** True while a download or install runs; the dialog then stays open. */
    val busy: Boolean get() = phase.let { it is UpdatePhase.Downloading || it == UpdatePhase.Verifying || it == UpdatePhase.Installing }

    init {
        // A finished update leaves its APK behind; drop files that are no longer newer than this build.
        scope.launch(Dispatchers.IO) {
            folder.listFiles()?.forEach { file ->
                val name = file.name.removePrefix("grafit-").removeSuffix(".part").removeSuffix(".apk")
                if (versionInRelease(name)?.let { isNewerVersion(it, version) } != true) file.delete()
            }
        }
        scope.launch {
            UpdateInstaller.events.collect { event ->
                when (event) {
                    null -> Unit
                    is InstallEvent.NeedsConfirmation -> phase = UpdatePhase.Confirming(event.confirm)
                    InstallEvent.Succeeded -> phase = UpdatePhase.Idle
                    is InstallEvent.Failed -> phase = UpdatePhase.Failed(event.message)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun installedInfo(): PackageInfo = app.packageManager.getPackageInfo(app.packageName, 0)

    fun check(manual: Boolean = false) {
        if (checking || busy) return
        checking = true; error = null; message = null
        scope.launch {
            try {
                val next = withContext(Dispatchers.IO) { service.latest(version, installedInfo().let { if (android.os.Build.VERSION.SDK_INT >= 28) it.longVersionCode else @Suppress("DEPRECATION") it.versionCode.toLong() }) }
                if (next != release) { phase = UpdatePhase.Idle; downloaded = null }
                release = next
                dismissed = false
                if (manual && next == null) message = if (service.noPublicReleases)
                    "Nincs nyilvánosan elérhető GitHub-kiadás. A repository és a közzétett Release legyen nyilvános."
                else service.missingApkVersion?.let {
                    "Elérhető a(z) $it kiadás, de nincs hozzá telepíthető APK-melléklet."
                } ?: "Nincs újabb, telepíthető stabil GitHub-kiadás. Azonos verziószámú APK nem számít új frissítésnek."
            } catch (e: CancellationException) { throw e }
            catch (e: Exception) { if (manual) message = "A frissítés nem ellenőrizhető. Ellenőrizd a kapcsolatot, és próbáld újra." }
            finally { checking = false }
        }
    }

    /** Downloads the release, checks it, and hands it to Android's installer. */
    fun start() {
        val target = release ?: return
        if (busy) return
        error = null
        UpdateInstaller.clear()
        downloaded?.takeIf { it.isFile }?.let { install(it); return }
        phase = UpdatePhase.Downloading(0, target.size)
        job = scope.launch {
            try {
                val file = withContext(Dispatchers.IO) {
                    var shown = -1L
                    downloader.download(target, File(folder, updateApkName(target.version)), cancelled = { !isActive }) { done, total ->
                        val percent = if (total > 0) done * 100 / total else 0
                        if (percent != shown) { shown = percent; phase = UpdatePhase.Downloading(done, total) }
                    }
                }
                phase = UpdatePhase.Verifying
                val problem = withContext(Dispatchers.IO) { UpdateInstaller.verify(app, file) }
                if (problem != null) { file.delete(); phase = UpdatePhase.Failed(problem); return@launch }
                downloaded = file
                install(file)
            } catch (e: CancellationException) {
                phase = UpdatePhase.Idle
                throw e
            } catch (e: ApkDownloadException) {
                phase = UpdatePhase.Failed(e.message ?: "A frissítés letöltése nem sikerült.")
            } catch (e: Exception) {
                phase = UpdatePhase.Failed("A frissítés letöltése nem sikerült. Ellenőrizd az internetkapcsolatot, és próbáld újra.")
            }
        }
    }

    private fun install(file: File) {
        if (!UpdateInstaller.canInstall(app)) { phase = UpdatePhase.NeedsPermission; return }
        phase = UpdatePhase.Installing
        job = scope.launch {
            try { withContext(Dispatchers.IO) { UpdateInstaller.install(app, file) } }
            catch (e: CancellationException) { throw e }
            catch (e: Exception) { phase = UpdatePhase.Failed("Az Android telepítője nem indítható el. Próbáld újra.") }
        }
    }

    fun permissionIntent(): Intent = UpdateInstaller.permissionIntent(app)

    /** Called when Grafit comes back to the screen, e.g. from the permission settings. */
    fun onResume() {
        if (phase == UpdatePhase.NeedsPermission && UpdateInstaller.canInstall(app)) downloaded?.let(::install)
    }

    fun cancel() {
        job?.cancel(); job = null
        phase = UpdatePhase.Idle
    }

    fun dismiss() {
        if (busy) return
        if (phase !is UpdatePhase.Confirming) phase = UpdatePhase.Idle
        dismissed = true
    }
    fun reportError(value: String) { error = value }
}
