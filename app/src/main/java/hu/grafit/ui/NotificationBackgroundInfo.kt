package hu.grafit.ui

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import hu.grafit.data.schoolZone
import hu.grafit.notifications.BackgroundNotificationStatus
import java.time.Instant
import java.time.format.DateTimeFormatter

@Composable
internal fun NotificationBackgroundInfo(enabled: Boolean, check: () -> Unit) {
    val context = LocalContext.current
    var status by remember { mutableStateOf(BackgroundNotificationStatus.read(context)) }
    DisposableEffect(context) {
        val preferences = context.getSharedPreferences(BackgroundNotificationStatus.PREFERENCES, Context.MODE_PRIVATE)
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, _ -> status = BackgroundNotificationStatus.read(context) }
        preferences.registerOnSharedPreferenceChangeListener(listener)
        onDispose { preferences.unregisterOnSharedPreferenceChangeListener(listener) }
    }
    SettingsGroup {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Háttérellenőrzés", style = MaterialTheme.typography.titleSmall)
            Text(if (status.lastSuccess > 0) "Utolsó sikeres ellenőrzés: " + Instant.ofEpochMilli(status.lastSuccess).atZone(schoolZone)
                .format(DateTimeFormatter.ofPattern("MM. dd. HH:mm")) else "Még nem volt sikeres háttérellenőrzés.", style = MaterialTheme.typography.bodySmall)
            if (status.error.isNotBlank()) Text(status.error, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
            OutlinedButton(onClick = check, enabled = enabled, modifier = Modifier.fillMaxWidth()) { Text("Ellenőrzés most") }
            SettingsHint("Az Android kb. 15 percenként ellenőrizhet, bezárt alkalmazásnál is. Az energiatakarékosság késleltetheti. Kényszerített leállítás után nyisd meg újra a Grafitot.")
        }
    }
}
