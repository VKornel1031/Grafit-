package hu.grafit.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import hu.grafit.BuildConfig
import hu.grafit.R

/** A dedicated page inside the app's normal back navigation, rather than a modal. */
@Composable
internal fun AboutScreen(vm: GrafitViewModel) {
    val uriHandler = LocalUriHandler.current
    var licence by rememberSaveable { mutableStateOf(false) }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(24.dp), verticalArrangement = Arrangement.spacedBy(24.dp)) {
        item {
            Column(Modifier.fillMaxWidth().padding(vertical = 16.dp), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Surface(shape = RoundedCornerShape(28.dp), shadowElevation = 6.dp) {
                    Image(painterResource(R.drawable.ic_grafit), "Grafit alkalmazásikon", Modifier.size(112.dp))
                }
                Text("Grafit", style = MaterialTheme.typography.displaySmall, fontWeight = FontWeight.Bold)
                Text("${BuildConfig.VERSION_NAME} · build ${BuildConfig.VERSION_CODE}",
                    style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Surface(shape = CircleShape, color = MaterialTheme.colorScheme.secondaryContainer,
                    contentColor = MaterialTheme.colorScheme.onSecondaryContainer) {
                    Row(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Icon(if (BuildConfig.DEVELOPER_BETA) Icons.Outlined.Science else Icons.Outlined.CheckCircle, null, Modifier.size(18.dp))
                        Text(if (BuildConfig.DEVELOPER_BETA) "Developer beta" else "Stable version", style = MaterialTheme.typography.labelLarge)
                    }
                }
                Text("Made By Kodi ❤️", style = MaterialTheme.typography.titleMedium)
            }
        }
        item {
            SettingsGroup {
                Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text("Alkalmazásfrissítések", style = MaterialTheme.typography.titleMedium)
                    OutlinedButton(onClick = { vm.updates.check(manual = true) }, enabled = !vm.updates.checking,
                        modifier = Modifier.fillMaxWidth()) {
                        Icon(Icons.Outlined.SystemUpdate, null, Modifier.size(20.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(if (vm.updates.checking) "Ellenőrzés…" else "GitHub-frissítés keresése")
                    }
                    vm.updates.message?.let { Text(it, style = MaterialTheme.typography.bodySmall) }
                    SettingsHint("Indításkor egyszer ellenőrizzük a stabil kiadásokat.")
                }
            }
        }
        item {
            SettingsGroup {
                SettingsLink("Weboldal", "grafit.kodiweb.hu", Icons.Outlined.Language) {
                    uriHandler.openUri("https://grafit.kodiweb.hu/")
                }
                HorizontalDivider(Modifier.padding(horizontal = 16.dp))
                SettingsLink("GitHub", "VKornel1031/Grafit-", Icons.Outlined.Code) {
                    uriHandler.openUri("https://github.com/VKornel1031/Grafit-")
                }
                HorizontalDivider(Modifier.padding(horizontal = 16.dp))
                SettingsLink("Licenc és közreműködők", "Firka · CC BY-NC-SA 4.0", Icons.Outlined.Info) { licence = !licence }
                if (licence) {
                    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("Natív Android kliens, Kotlin és Jetpack Compose alapokon.\n\nA KRÉTA-integráció és a navigáció a QwIT Development és közreműködői Firka projektjének adaptációja.\n\nCC BY-NC-SA 4.0 · Nem kereskedelmi felhasználás.\n\nA Grafit független alkalmazás.",
                            style = MaterialTheme.typography.bodyMedium)
                        TextButton(onClick = { uriHandler.openUri("https://github.com/QwIT-Development/firka") }) { Text("Firka projekt a GitHubon") }
                    }
                }
            }
        }
    }
}
