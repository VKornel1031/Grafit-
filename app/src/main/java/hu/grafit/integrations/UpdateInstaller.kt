package hu.grafit.integrations

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import java.io.File
import java.io.FileInputStream

/** What the system package installer reported for the last update session. */
sealed interface InstallEvent {
    /** Android wants the user to confirm; [confirm] reopens the confirmation screen. */
    data class NeedsConfirmation(val confirm: Intent) : InstallEvent
    data object Succeeded : InstallEvent
    data class Failed(val message: String) : InstallEvent
}

/**
 * Installs a downloaded update with Android's PackageInstaller session API. The APK is streamed
 * from the app's own cache into the session, so no file sharing component is needed.
 */
object UpdateInstaller {
    private const val ACTION_STATUS = "hu.grafit.action.UPDATE_INSTALL_STATUS"
    private val state = MutableStateFlow<InstallEvent?>(null)
    val events: StateFlow<InstallEvent?> = state

    fun clear() { state.value = null }
    internal fun publish(event: InstallEvent) { state.value = event }

    /** True when the user allowed Grafit to install apps ("Install unknown apps"). */
    fun canInstall(context: Context): Boolean = context.packageManager.canRequestPackageInstalls()

    /** Opens Grafit's own "Install unknown apps" switch in the system settings. */
    fun permissionIntent(context: Context): Intent =
        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))

    /**
     * Checks the downloaded APK before handing it to Android, so a wrong file fails with a clear
     * message instead of the installer's generic "App not installed". Returns an error or null.
     */
    fun verify(context: Context, apk: File): String? {
        val pm = context.packageManager
        val archive = archiveInfo(pm, apk) ?: return "A letöltött fájl nem érvényes Android-csomag."
        if (archive.packageName != context.packageName) return "A letöltött APK nem a Grafit csomagja."
        val installed = installedInfo(context)
        if (versionCode(archive) <= versionCode(installed))
            return "A letöltött APK (build ${versionCode(archive)}) nem újabb a telepítettnél (build ${versionCode(installed)})."
        val newCerts = certificates(archive)
        val oldCerts = certificates(installed)
        // Key rotation keeps old certificates in the lineage, so any shared certificate is enough.
        if (newCerts.isNotEmpty() && oldCerts.isNotEmpty() && newCerts.intersect(oldCerts).isEmpty())
            return "A frissítés más kulccsal van aláírva, mint a telepített Grafit, ezért az Android nem tudná telepíteni. " +
                "A telepített változatot ugyanazzal a kulccsal aláírt kiadásra kell cserélni."
        return null
    }

    /** Starts the install. The result arrives in [events]. */
    fun install(context: Context, apk: File) {
        state.value = null
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(context.packageName)
            setSize(apk.length())
            setInstallReason(PackageManager.INSTALL_REASON_USER)
        }
        val id = installer.createSession(params)
        val session = installer.openSession(id)
        try {
            FileInputStream(apk).use { input ->
                session.openWrite("grafit.apk", 0, apk.length()).use { output ->
                    input.copyTo(output, 64 * 1024)
                    session.fsync(output)
                }
            }
            val callback = Intent(context, UpdateInstallReceiver::class.java).setAction(ACTION_STATUS)
                .setPackage(context.packageName)
            // Mutable: the installer fills in the status extras. The intent is explicit.
            val pending = PendingIntent.getBroadcast(context, id, callback,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
            session.commit(pending.intentSender)
            session.close()
        } catch (e: Exception) {
            runCatching { session.abandon() }
            throw e
        }
    }

    internal fun failureMessage(status: Int, detail: String?): String = when (status) {
        PackageInstaller.STATUS_FAILURE_ABORTED -> "A telepítés megszakadt. Próbáld újra, és erősítsd meg a telepítést."
        PackageInstaller.STATUS_FAILURE_BLOCKED -> "Az Android vagy a Play Protect letiltotta a telepítést."
        PackageInstaller.STATUS_FAILURE_CONFLICT -> "A frissítés ütközik a telepített Grafittal (eltérő aláírás)."
        PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "A frissítés nem kompatibilis ezzel az eszközzel."
        PackageInstaller.STATUS_FAILURE_INVALID -> "A letöltött APK érvénytelen vagy sérült."
        PackageInstaller.STATUS_FAILURE_STORAGE -> "Nincs elég szabad tárhely a frissítéshez."
        else -> "A telepítés nem sikerült." + (detail?.takeIf { it.isNotBlank() }?.let { " ($it)" } ?: "")
    }

    @Suppress("DEPRECATION")
    private fun archiveInfo(pm: PackageManager, apk: File): PackageInfo? {
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        return if (Build.VERSION.SDK_INT >= 33) pm.getPackageArchiveInfo(apk.path, PackageManager.PackageInfoFlags.of(flags.toLong()))
        else pm.getPackageArchiveInfo(apk.path, flags)
    }

    @Suppress("DEPRECATION")
    private fun installedInfo(context: Context): PackageInfo {
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        return if (Build.VERSION.SDK_INT >= 33) pm.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(flags.toLong()))
        else pm.getPackageInfo(context.packageName, flags)
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun certificates(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.let {
            it.apkContentsSigners.orEmpty().toList() + it.signingCertificateHistory.orEmpty().toList()
        } else info.signatures?.toList()
        return signatures.orEmpty().map { it.toCharsString() }.toSet()
    }
}

/** Receives the PackageInstaller session status. Not exported: only our own PendingIntent reaches it. */
class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirm = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                else @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_INTENT)
                if (confirm == null) {
                    UpdateInstaller.publish(InstallEvent.Failed(UpdateInstaller.failureMessage(status, null)))
                    return
                }
                confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                UpdateInstaller.publish(InstallEvent.NeedsConfirmation(confirm))
                // Works while Grafit is on screen; otherwise the dialog offers a button for it.
                runCatching { context.startActivity(confirm) }
            }
            PackageInstaller.STATUS_SUCCESS -> UpdateInstaller.publish(InstallEvent.Succeeded)
            else -> UpdateInstaller.publish(InstallEvent.Failed(
                UpdateInstaller.failureMessage(status, intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE))))
        }
    }
}
