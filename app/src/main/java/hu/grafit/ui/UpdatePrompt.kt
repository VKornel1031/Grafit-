package hu.grafit.ui

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import hu.grafit.data.releasePageUrl
import java.util.Locale

private fun megabytes(bytes: Long): String = String.format(Locale.ROOT, "%.1f MB", bytes / 1_048_576.0)

@Composable
internal fun UpdatePrompt(updates: UpdateController) {
    val context = LocalContext.current
    val release = updates.release
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { updates.onResume() }
    if (release == null || updates.dismissed) return
    val phase = updates.phase
    fun open(intent: Intent, failure: String) {
        runCatching { context.startActivity(intent) }.onFailure { updates.reportError(failure) }
    }
    fun openReleasePage() = open(Intent(Intent.ACTION_VIEW, Uri.parse(releasePageUrl(release.version)))
        .addCategory(Intent.CATEGORY_BROWSABLE), "A böngésző nem nyitható meg. Próbáld újra egy telepített böngészővel.")

    AlertDialog(onDismissRequest = updates::dismiss,
        title = { Text("Elérhető a Grafit ${release.version}") }, text = {
            Column(Modifier.heightIn(max = 380.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Telepített változat: ${updates.version}")
                when (phase) {
                    UpdatePhase.Idle -> {
                        if (release.notes.isNotBlank()) Text(release.notes, style = MaterialTheme.typography.bodySmall)
                        Text("A Grafit letölti a frissítést (${megabytes(release.size)}) a hivatalos GitHub-kiadásból, ellenőrzi, majd elindítja az Android telepítőjét. Az adataid megmaradnak.",
                            style = MaterialTheme.typography.bodySmall)
                    }
                    is UpdatePhase.Downloading -> {
                        val fraction = if (phase.total > 0) (phase.done.toFloat() / phase.total).coerceIn(0f, 1f) else 0f
                        Text("Letöltés… ${(fraction * 100).toInt()}%")
                        LinearProgressIndicator(progress = { fraction }, modifier = Modifier.fillMaxWidth())
                        Text("${megabytes(phase.done)} / ${megabytes(phase.total)}", style = MaterialTheme.typography.bodySmall)
                    }
                    UpdatePhase.Verifying -> {
                        Text("A letöltött csomag ellenőrzése…")
                        LinearProgressIndicator(Modifier.fillMaxWidth())
                    }
                    UpdatePhase.NeedsPermission -> Text("A frissítés letöltve. A telepítéshez engedélyezd a Grafitnak az „Ismeretlen alkalmazások telepítése” beállítást, majd lépj vissza ide: a telepítés magától folytatódik.",
                        style = MaterialTheme.typography.bodySmall)
                    UpdatePhase.Installing -> {
                        Text("Az Android telepítőjének indítása…")
                        LinearProgressIndicator(Modifier.fillMaxWidth())
                    }
                    is UpdatePhase.Confirming -> Text("Erősítsd meg a frissítést az Android ablakában. Ha nem jelent meg, nyisd meg az alábbi gombbal.",
                        style = MaterialTheme.typography.bodySmall)
                    is UpdatePhase.Failed -> Text(phase.message, color = MaterialTheme.colorScheme.error)
                }
                updates.error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            }
        }, confirmButton = {
            when (phase) {
                UpdatePhase.Idle -> TextButton(onClick = updates::start) { Text("Letöltés és telepítés") }
                UpdatePhase.NeedsPermission -> TextButton(onClick = {
                    open(updates.permissionIntent(), "A beállítás nem nyitható meg. Engedélyezd kézzel: Beállítások › Alkalmazások › Grafit › Ismeretlen alkalmazások telepítése.")
                }) { Text("Engedély megadása") }
                is UpdatePhase.Confirming -> TextButton(onClick = {
                    open(phase.confirm, "Az Android telepítője nem nyitható meg.")
                }) { Text("Telepítés") }
                is UpdatePhase.Failed -> TextButton(onClick = updates::start) { Text("Újra") }
                else -> TextButton(onClick = updates::cancel) { Text("Megszakítás") }
            }
        },
        dismissButton = {
            when (phase) {
                is UpdatePhase.Failed -> Row {
                    TextButton(onClick = { openReleasePage() }) { Text("GitHub-oldal") }
                    TextButton(onClick = updates::dismiss) { Text("Később") }
                }
                is UpdatePhase.Downloading, UpdatePhase.Verifying, UpdatePhase.Installing -> Unit
                else -> TextButton(onClick = updates::dismiss) { Text("Később") }
            }
        })
}
