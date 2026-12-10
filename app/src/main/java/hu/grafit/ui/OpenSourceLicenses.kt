package hu.grafit.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import hu.grafit.data.LicensedComponent
import hu.grafit.data.parseLicenseCatalog
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Offline licence catalogue. Texts are packaged with the APK, never loaded in a WebView. */
@Composable
internal fun OpenSourceLicenses(onClose: () -> Unit) {
    val context = LocalContext.current
    var components by remember { mutableStateOf<List<LicensedComponent>?>(null) }
    var failure by remember { mutableStateOf(false) }
    var selectedId by rememberSaveable { mutableStateOf<String?>(null) }
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf("all") }
    LaunchedEffect(Unit) {
        runCatching { withContext(Dispatchers.IO) {
            context.assets.open("open_source/catalog.json").bufferedReader().use { parseLicenseCatalog(it.readText()) }
        } }.onSuccess { components = it }.onFailure { failure = true }
    }
    val selected = components?.firstOrNull { it.id == selectedId }
    fun back() { if (selectedId != null) selectedId = null else onClose() }
    Dialog(onDismissRequest = ::back, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        BackHandler(onBack = ::back)
        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()) {
                Row(Modifier.fillMaxWidth().padding(8.dp)) {
                    IconButton(onClick = ::back) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, if (selected == null) "Licencek bezárása" else "Vissza a licencekhez")
                    }
                    Text(selected?.name ?: "Licencek és közreműködők", Modifier.weight(1f).padding(12.dp),
                        style = MaterialTheme.typography.titleLarge)
                }
                when {
                    failure -> Text("A licencek nem tölthetők be. Nyisd meg újra ezt az oldalt.", Modifier.padding(24.dp))
                    components == null -> CircularProgressIndicator(Modifier.padding(24.dp))
                    selected != null -> ComponentLicenseDetails(selected)
                    else -> {
                        OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                            label = { Text("Keresés név, verzió vagy licenc alapján") }, singleLine = true)
                        Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            listOf("all" to "Mind", "runtime" to "Alkalmazás", "test" to "Teszt és fejlesztés", "build-tool" to "Eszközök").forEach { (key, title) ->
                                FilterChip(category == key, { category = key }, label = { Text(title) })
                            }
                        }
                        val visible = components.orEmpty().filter { item ->
                            (category == "all" || category in item.scopes || category == "test" && item.scopes.any { it in listOf("debug", "unit-test", "android-test") }) &&
                                (query.isBlank() || listOf(item.name, item.id, item.license, item.version).any { it.contains(query, ignoreCase = true) })
                        }
                        LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            item {
                                Text("${visible.size} komponens · teljes licencszövegek internet nélkül. A fejlesztési eszközök és tesztkönyvtárak külön jelölést kapnak; ezek nem mind részei a kiadási APK-nak.",
                                    style = MaterialTheme.typography.bodySmall)
                            }
                            items(visible, key = { it.id }) { item ->
                                OutlinedCard(onClick = { selectedId = item.id }, modifier = Modifier.fillMaxWidth()) {
                                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                        Text(item.name, fontWeight = FontWeight.SemiBold)
                                        Text(item.version, style = MaterialTheme.typography.labelMedium)
                                        Text(item.license, style = MaterialTheme.typography.bodySmall)
                                    }
                                }
                            }
                            if (visible.isEmpty()) item { Text("Nincs találat.") }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ComponentLicenseDetails(component: LicensedComponent) {
    val context = LocalContext.current
    var sections by remember(component.id) { mutableStateOf<List<Pair<String, String>>?>(null) }
    LaunchedEffect(component.id) {
        sections = withContext(Dispatchers.IO) {
            component.documents.flatMap { doc ->
                val text = runCatching { context.assets.open("open_source/${doc.file}").bufferedReader().use { it.readText() } }
                    .getOrElse { "A licencszöveg nem olvasható." }
                // Bound text layout work even for the full Android build-tools NOTICE file.
                text.chunked(4000).mapIndexed { index, part -> (if (index == 0) doc.title else "") to part }
            }
        }
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item {
            SelectionContainer { Text("${component.id}\n${component.license}\n${component.website}", style = MaterialTheme.typography.bodySmall) }
        }
        if (component.note.isNotBlank()) item { Text(component.note, style = MaterialTheme.typography.bodyMedium) }
        if (sections == null) item { CircularProgressIndicator() }
        items(sections.orEmpty()) { (title, text) ->
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (title.isNotBlank()) Text(title, style = MaterialTheme.typography.titleMedium)
                SelectionContainer { Text(text, style = MaterialTheme.typography.bodySmall) }
            }
        }
    }
}
