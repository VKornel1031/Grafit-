package hu.grafit.ui

import android.os.Build
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.ui.unit.IntOffset
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import hu.grafit.BuildConfig

internal enum class SettingsPage(val title: String, val icon: ImageVector, val keywords: String, val inHub: Boolean = true) {
    Appearance("Megjelenés", Icons.Outlined.Palette, "téma sötét világos material you szín kiemelőszín pill sáv fekete karácsony hóesés ünnep"),
    Cards("Kártyák és betűk", Icons.Outlined.TextFields, "kártya lekerekítés kompakt betű betűméret talpas monospace", inHub = false),
    Advanced("Saját színek és CSS", Icons.Outlined.ColorLens, "css jegyszín színszerep egyéni visszaállítás", inHub = false),
    SubjectColors("Tantárgyszínek", Icons.Outlined.Palette, "tantárgy szín színek órarend jelölés", inHub = false),
    HomeAndNavigation("Kezdőlap és navigáció", Icons.Outlined.SpaceDashboard, "kezdőlap összesítő jegyek teendők órarend alsó sáv hiányzások"),
    Notifications("Értesítések", Icons.Outlined.Notifications, "értesítés jegy házi dolgozat gyengébb szöveg próba"),
    LiveLesson("Élő tanóra", Icons.Outlined.Timer, "élő tanóra visszaszámlálás állapotsáv"),
    Privacy("Adatvédelem", Icons.Outlined.VisibilityOff, "jegyek elrejtése rejtés"),
    Motion("Mozgás és teljesítmény", Icons.Outlined.Speed, "120 hz 60 hz képfrissítés rezgés animáció konfetti ünneplés ötös"),
    About("A Grafitról", Icons.Outlined.Info, "frissítés verzió licenc github névjegy")
}

@Composable
internal fun Settings(vm: GrafitViewModel, page: SettingsPage?, onPage: (SettingsPage) -> Unit) {
    fun depth(p: SettingsPage?) = when (p) { null -> 0; SettingsPage.Cards, SettingsPage.Advanced, SettingsPage.SubjectColors -> 2; else -> 1 }
    val reduced = rememberReducedMotion()
    AnimatedContent(page, label = "settingsPage", transitionSpec = {
        if (reduced) EnterTransition.None togetherWith ExitTransition.None
        else {
            val forward = depth(targetState) >= depth(initialState)
            val enter = tween<IntOffset>(320, easing = FirkaMotion.easeOut)
            val exit = tween<IntOffset>(220, easing = FirkaMotion.easeIn)
            (slideInHorizontally(enter) { if (forward) it / 5 else -it / 5 } + fadeIn(tween(260, 60))) togetherWith
                (slideOutHorizontally(exit) { if (forward) -it / 8 else it / 8 } + fadeOut(tween(160)))
        }
    }) { current -> SettingsPageContent(vm, current, onPage) }
}

@Composable
private fun SettingsPageContent(vm: GrafitViewModel, page: SettingsPage?, onPage: (SettingsPage) -> Unit) {
    when (page) {
        null -> SettingsHub(vm, onPage)
        else -> Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            when (page) {
                SettingsPage.Appearance -> AppearanceSettings(vm, onPage)
                SettingsPage.Cards -> CardAndTextSettings(vm)
                SettingsPage.Advanced -> AppearanceOptions(vm)
                SettingsPage.SubjectColors -> SubjectColorSettings(vm)
                SettingsPage.HomeAndNavigation -> HomeNavigationSettings(vm)
                SettingsPage.Notifications -> NotificationSettings(vm)
                SettingsPage.LiveLesson -> LiveLessonSettings(vm)
                SettingsPage.Privacy -> SettingsGroup {
                    SettingToggle("Jegyek elrejtése", vm.appearance.hideGrades, "Érintsd meg a jegyet a felfedéshez") {
                        vm.customize(vm.appearance.copy(hideGrades = it))
                    }
                }
                SettingsPage.Motion -> MotionSettings(vm)
                SettingsPage.About -> AboutSettings(vm)
            }
            Spacer(Modifier.height(24.dp))
        }
    }
}

@Composable
private fun SettingsHub(vm: GrafitViewModel, onPage: (SettingsPage) -> Unit) {
    var query by rememberSaveable { mutableStateOf("") }
    val a = vm.appearance
    val term = query.trim().lowercase()
    val pages = SettingsPage.entries.filter { page ->
        if (term.isEmpty()) page.inHub else page.title.lowercase().contains(term) || page.keywords.contains(term)
    }
    fun subtitle(page: SettingsPage) = when (page) {
        SettingsPage.Appearance -> if (a.christmas) "Karácsonyi mód bekapcsolva" else "Téma, színek, alsó sáv"
        SettingsPage.Cards -> "Kártyastílus, lekerekítés, betűk"
        SettingsPage.Advanced -> "Jegyszínek, színszerepek, CSS-téma"
        SettingsPage.SubjectColors -> if (a.subjectColors) "Bekapcsolva" else "Kikapcsolva"
        SettingsPage.HomeAndNavigation -> "Mi látszik a kezdőlapon és a sávban"
        SettingsPage.Notifications -> if (vm.notificationOptions.enabled) "Bekapcsolva" else "Kikapcsolva"
        SettingsPage.LiveLesson -> if (vm.notificationOptions.liveLesson) "Visszaszámlálás bekapcsolva" else "Kikapcsolva"
        SettingsPage.Privacy -> if (a.hideGrades) "Jegyek elrejtve" else "Jegyek láthatók"
        SettingsPage.Motion -> "${if (a.refreshRate == 120) "120" else "60"} Hz · rezgés ${if (a.haptics) "be" else "ki"}"
        SettingsPage.About -> "${vm.updates.version} · frissítések, licenc"
    }
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        item {
            OutlinedTextField(query, { query = it.take(40) }, Modifier.fillMaxWidth(), singleLine = true,
                shape = CircleShape, placeholder = { Text("Beállítás keresése") },
                leadingIcon = { Icon(Icons.Outlined.Search, null) },
                trailingIcon = { if (query.isNotEmpty()) IconButton(onClick = { query = "" }) { Icon(Icons.Outlined.Close, "Keresés törlése") } })
        }
        item {
            if (pages.isEmpty()) Text("Nincs ilyen beállítás.", Modifier.padding(8.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
            else SettingsGroup {
                pages.forEachIndexed { index, page ->
                    if (index > 0) HorizontalDivider(Modifier.padding(start = 72.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = .5f))
                    SettingsLink(page.title, subtitle(page), page.icon) { onPage(page) }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AppearanceSettings(vm: GrafitViewModel, onPage: (SettingsPage) -> Unit) {
    val a = vm.appearance
    AppearancePreview(a)
    SettingsLabel("Téma")
    val modes = listOf("system" to "Rendszer", "light" to "Világos", "dark" to "Sötét")
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        modes.forEachIndexed { index, (mode, label) ->
            SegmentedButton(selected = a.mode == mode, onClick = { vm.customize(a.copy(mode = mode)) },
                shape = SegmentedButtonDefaults.itemShape(index, modes.size)) { Text(label) }
        }
    }
    SettingsGroup {
        if (Build.VERSION.SDK_INT >= 31) SettingToggle("Material You", a.dynamic && !a.christmas, "Színek a háttérképből", enabled = !a.christmas) {
            vm.customize(a.copy(dynamic = it))
        }
        Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(if (Build.VERSION.SDK_INT >= 31) "Vagy saját kiemelőszín" else "Kiemelőszín", style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant)
            val labels = listOf("Zsálya", "Kék", "Mályva", "Agyag", "Grafit", "Türkiz", "Bordó")
            Row(Modifier.horizontalScroll(rememberScrollState()).alpha(if (a.christmas) .38f else 1f), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                seeds.forEachIndexed { index, color ->
                    val selected = !a.dynamic && a.color == index
                    Surface(onClick = { if (!a.christmas) vm.customize(a.copy(color = index, dynamic = false)) }, shape = CircleShape, color = color,
                        modifier = Modifier.size(40.dp).then(if (selected) Modifier.border(3.dp, MaterialTheme.colorScheme.onSurface, CircleShape) else Modifier)) {
                        Box(contentAlignment = Alignment.Center) {
                            if (selected) Icon(Icons.Outlined.Check, "${labels[index]} kiválasztva", Modifier.size(18.dp), tint = androidx.compose.ui.graphics.Color.White)
                        }
                    }
                }
            }
            if (a.christmas) Text("A karácsonyi mód saját színeket használ.", style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
    SettingsLabel("Ünnepi")
    SettingsGroup {
        SettingToggle("Karácsonyi mód", a.christmas, "Piros-zöld-arany téma és ünnepi üdvözlés") { vm.customize(a.copy(christmas = it)) }
        SettingToggle("Hóesés", a.snow, "Finoman hulló hó a képernyőn", enabled = a.christmas) { vm.customize(a.copy(snow = it)) }
    }
    SettingsLabel("Sávok")
    SettingsGroup {
        SettingToggle("Lebegő, pill alakú alsó sáv", a.pillNavigation) { vm.customize(a.copy(pillNavigation = it)) }
        SettingToggle("Pill alakú felső sáv", a.pillToolbar) { vm.customize(a.copy(pillToolbar = it)) }
        SettingToggle("Feliratok mindig látszanak", a.navigationLabels) { vm.customize(a.copy(navigationLabels = it)) }
        SettingToggle("Tiszta fekete sötét mód", a.pureBlack) { vm.customize(a.copy(pureBlack = it)) }
    }
    SettingsGroup {
        SettingsLink("Kártyák és betűk", "${cardStyleLabel(a.cardStyle)} · ${a.radius.toInt()} px · ${(a.textScale * 100).toInt()}%",
            SettingsPage.Cards.icon) { onPage(SettingsPage.Cards) }
        HorizontalDivider(Modifier.padding(start = 72.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = .5f))
        SettingsLink("Tantárgyszínek", if (a.subjectColors) "Színes jelölés az órarendben és a jegyeknél" else "Kikapcsolva",
            SettingsPage.SubjectColors.icon) { onPage(SettingsPage.SubjectColors) }
        HorizontalDivider(Modifier.padding(start = 72.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = .5f))
        SettingsLink("Haladó: saját színek és CSS", "Jegyszínek, színszerepek, CSS-téma", SettingsPage.Advanced.icon) { onPage(SettingsPage.Advanced) }
    }
}

private fun cardStyleLabel(style: String) = when (style) { "filled" -> "Kitöltött"; "elevated" -> "Árnyékos"; else -> "Körvonalas" }

/** A miniature of the app that follows the current settings, so changes are visible before leaving the page. */
@Composable
private fun AppearancePreview(a: Appearance) {
    val c = MaterialTheme.colorScheme
    val corner = RoundedCornerShape((a.radius / 2).dp)
    Surface(shape = MaterialTheme.shapes.extraLarge, color = c.surfaceContainerHigh) {
        Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("ÉLŐ ELŐNÉZET", style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant)
            Column(Modifier.fillMaxWidth().background(c.background, RoundedCornerShape(16.dp)).padding(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(Modifier.fillMaxWidth().height(22.dp).background(if (a.pillToolbar) c.surfaceContainer else c.background,
                    if (a.pillToolbar) CircleShape else RoundedCornerShape(0.dp)))
                Box(Modifier.fillMaxWidth().height(40.dp).background(c.primaryContainer, corner))
                Box(Modifier.fillMaxWidth(.7f).height(26.dp).background(c.surfaceContainerLow, corner)
                    .then(if (a.cardStyle == "outlined") Modifier.border(1.dp, c.outlineVariant, corner) else Modifier))
                val barShape = if (a.pillNavigation) CircleShape else RoundedCornerShape(0.dp)
                Row(Modifier.align(Alignment.CenterHorizontally).fillMaxWidth(if (a.pillNavigation) .82f else 1f).height(36.dp)
                    .background(if (a.pillNavigation) c.surfaceContainer else c.surfaceContainerLow, barShape).padding(5.dp),
                    horizontalArrangement = Arrangement.SpaceAround, verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.width(44.dp).fillMaxHeight().background(c.primaryContainer, CircleShape))
                    repeat(3) { Box(Modifier.size(12.dp).background(c.onSurfaceVariant.copy(alpha = .6f), CircleShape)) }
                }
            }
        }
    }
}

@Composable
private fun CardAndTextSettings(vm: GrafitViewModel) {
    val a = vm.appearance
    val c = MaterialTheme.colorScheme
    AppearancePreview(a)
    SettingsLabel("Kártyastílus")
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        listOf("filled" to "Kitöltött", "outlined" to "Körvonalas", "elevated" to "Árnyékos").forEach { (style, label) ->
            ChoiceTile(label, a.cardStyle == style, Modifier.weight(1f), { vm.customize(a.copy(cardStyle = style)) }) {
                Surface(Modifier.fillMaxWidth(.82f).height(42.dp), shape = RoundedCornerShape((a.radius / 2).dp),
                    color = if (style == "filled") c.surfaceContainerHighest else c.surfaceContainerLow,
                    border = if (style == "outlined") androidx.compose.foundation.BorderStroke(1.dp, c.outline) else null,
                    shadowElevation = if (style == "elevated") 4.dp else 0.dp) {
                    Column(Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Box(Modifier.fillMaxWidth(.7f).height(6.dp).background(c.primary.copy(alpha = .7f), CircleShape))
                        Box(Modifier.fillMaxWidth(.45f).height(6.dp).background(c.onSurfaceVariant.copy(alpha = .4f), CircleShape))
                    }
                }
            }
        }
    }
    SettingsGroup {
        SettingsSlider("Lekerekítés", "${a.radius.toInt()} px", a.radius, 0f..40f, 9,
            start = { Icon(Icons.Outlined.CropSquare, null, Modifier.size(18.dp)) }, end = { Icon(Icons.Outlined.Circle, null, Modifier.size(18.dp)) }) {
            vm.customize(a.copy(radius = it))
        }
        SettingToggle("Kompakt kártyák", a.compact, "Kevesebb térköz a listákban") { vm.customize(a.copy(compact = it)) }
    }
    SettingsLabel("Betűtípus")
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        listOf(Triple("sans", "Letisztult", androidx.compose.ui.text.font.FontFamily.SansSerif),
            Triple("serif", "Talpas", androidx.compose.ui.text.font.FontFamily.Serif),
            Triple("mono", "Monospace", androidx.compose.ui.text.font.FontFamily.Monospace)).forEach { (family, label, font) ->
            ChoiceTile(label, a.fontFamily == family, Modifier.weight(1f), { vm.customize(a.copy(fontFamily = family)) }) {
                Text("Aa", style = MaterialTheme.typography.headlineMedium.copy(fontFamily = font), color = c.onSurface)
            }
        }
    }
    SettingsGroup {
        SettingsSlider("Betűméret", "${(a.textScale * 100).toInt()}%", a.textScale, .85f..1.3f, 8,
            start = { Text("A", style = MaterialTheme.typography.labelMedium) }, end = { Text("A", style = MaterialTheme.typography.titleLarge) }) {
            vm.customize(a.copy(textScale = it))
        }
        Box(Modifier.padding(start = 16.dp, end = 16.dp, bottom = 12.dp)) { SettingsHint("A rendszer betűmérete továbbra is érvényes.") }
    }
}

@Composable
private fun HomeNavigationSettings(vm: GrafitViewModel) {
    val a = vm.appearance
    SettingsLabel("Kezdőlap")
    SettingsGroup {
        SettingToggle("Tanulmányi összesítő", a.homeMetrics) { vm.customize(a.copy(homeMetrics = it)) }
        SettingToggle("Legutóbbi jegyek", a.homeGrades) { vm.customize(a.copy(homeGrades = it)) }
        SettingToggle("Teendők és hírek", a.homeTasks) { vm.customize(a.copy(homeTasks = it)) }
        SettingToggle("Mai órarend", a.homeTimetable) { vm.customize(a.copy(homeTimetable = it)) }
    }
    SettingsLabel("Alsó sáv")
    SettingsGroup {
        SettingToggle("Jegyek az alsó sávban", a.showGrades) { vm.customize(a.copy(showGrades = it)) }
        SettingToggle("Hiányzások az alsó sávban", a.showAbsences) { vm.customize(a.copy(showAbsences = it)) }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MotionSettings(vm: GrafitViewModel) {
    val a = vm.appearance
    val highRefreshSupported = supports120Hz()
    SettingsLabel("Képfrissítés")
    SettingsGroup {
        Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                SegmentedButton(selected = a.refreshRate == 60 || !highRefreshSupported, onClick = { vm.customize(a.copy(refreshRate = 60)) },
                    shape = SegmentedButtonDefaults.itemShape(0, 2)) { Text("60 Hz") }
                SegmentedButton(selected = a.refreshRate == 120 && highRefreshSupported, onClick = { vm.customize(a.copy(refreshRate = 120)) },
                    enabled = highRefreshSupported, shape = SegmentedButtonDefaults.itemShape(1, 2)) { Text("120 Hz") }
            }
            SettingsHint(if (highRefreshSupported) "Az Android energiatakarékossága felülírhatja." else "Ez a kijelző nem kínál 120 Hz-et.")
        }
    }
    SettingsGroup {
        SettingToggle("Rezgés lapváltáskor", a.haptics) { vm.customize(a.copy(haptics = it)) }
        SettingToggle("Ünneplés ötösnél", a.celebrations, "Konfetti, amikor új 5-öst kapsz") { vm.customize(a.copy(celebrations = it)) }
    }
}

@Composable
private fun AboutSettings(vm: GrafitViewModel) {
    val uriHandler = androidx.compose.ui.platform.LocalUriHandler.current
    var about by remember { mutableStateOf(false) }
    SettingsGroup {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Telepített változat: ${vm.updates.version}", style = MaterialTheme.typography.bodyLarge)
            Button(onClick = { vm.updates.check(manual = true) }, enabled = !vm.updates.checking, shape = CircleShape, modifier = Modifier.fillMaxWidth()) {
                Icon(Icons.Outlined.SystemUpdate, null, Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(if (vm.updates.checking) "Ellenőrzés…" else "GitHub-frissítés keresése")
            }
            vm.updates.message?.let { Text(it, style = MaterialTheme.typography.bodySmall) }
            SettingsHint("Indításkor egyszer ellenőrizzük a stabil kiadásokat.")
        }
    }
    SettingsGroup {
        SettingsLink("A Grafitról és a licencről", "Firka-alapok, CC BY-NC-SA 4.0", Icons.Outlined.Info) { about = true }
    }
    if (about) SettingsDialog(Icons.Outlined.Info, "Grafit ${BuildConfig.VERSION_NAME}", { about = false }, "Rendben", { about = false }, dismissLabel = null) {
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Text("Natív Android kliens, Kotlin és Jetpack Compose alapokon.\n\nA KRÉTA-integráció és a navigáció a QwIT Development és közreműködői Firka projektjének adaptációja.\n\nCC BY-NC-SA 4.0 · Nem kereskedelmi felhasználás.\ngithub.com/QwIT-Development/firka\n\nA Grafit független alkalmazás.")
                TextButton(onClick = { uriHandler.openUri("https://grafit.kodiweb.hu/") }, modifier = Modifier.fillMaxWidth()) {
                    Icon(Icons.Outlined.OpenInNew, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text("grafit.kodiweb.hu")
                }
                Text("Made By Kodi ❤️", Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
            }
        }
}

// Shared building blocks so every settings page looks and behaves the same.

@Composable
internal fun SettingsGroup(content: @Composable ColumnScope.() -> Unit) {
    Surface(Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.large, color = MaterialTheme.colorScheme.surfaceContainerLow) {
        Column(Modifier.padding(vertical = 4.dp), content = content)
    }
}

@Composable
internal fun SettingsLabel(text: String) {
    Text(text, Modifier.padding(start = 8.dp, top = 4.dp), style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.SemiBold)
}

@Composable
internal fun SettingsHint(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
internal fun SettingToggle(title: String, checked: Boolean, subtitle: String? = null, enabled: Boolean = true, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().alpha(if (enabled) 1f else .38f).padding(start = 16.dp, end = 8.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f).padding(end = 12.dp)) {
            Text(title, style = MaterialTheme.typography.bodyLarge)
            if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        FirkaSwitch(label = title, checked = checked, onCheckedChange = { if (enabled) onChange(it) })
    }
}

@Composable
internal fun SettingsLink(title: String, subtitle: String?, icon: ImageVector, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        Box(Modifier.size(40.dp).background(MaterialTheme.colorScheme.primaryContainer, CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, null, Modifier.size(22.dp), tint = MaterialTheme.colorScheme.onPrimaryContainer)
        }
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodyLarge)
            if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Icon(Icons.Outlined.ChevronRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
internal fun ChoiceChips(options: List<Pair<String, String>>, selected: String, change: (String) -> Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { (value, label) -> FilterChip(selected == value, { change(value) }, label = { Text(label) }) }
    }
}

/** App-style editor dialog: icon on top, pill confirm button. */
@Composable
internal fun SettingsDialog(icon: ImageVector, title: String, onDismiss: () -> Unit, confirmLabel: String, onConfirm: () -> Unit,
                            confirmEnabled: Boolean = true, dismissLabel: String? = "Mégse", content: @Composable ColumnScope.() -> Unit) {
    AlertDialog(onDismissRequest = onDismiss, icon = { Icon(icon, null) },
        title = { Text(title, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth()) },
        text = { Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp), content = content) },
        confirmButton = { Button(onClick = onConfirm, enabled = confirmEnabled, shape = CircleShape) { Text(confirmLabel) } },
        dismissButton = if (dismissLabel != null) ({ TextButton(onClick = onDismiss) { Text(dismissLabel) } }) else null,
        shape = MaterialTheme.shapes.extraLarge)
}

/** Selectable visual tile, used for the card style and font pickers. */
@Composable
internal fun ChoiceTile(label: String, selected: Boolean, modifier: Modifier, onClick: () -> Unit, preview: @Composable BoxScope.() -> Unit) {
    val c = MaterialTheme.colorScheme
    Surface(onClick = onClick, modifier = modifier, shape = MaterialTheme.shapes.large,
        color = if (selected) c.secondaryContainer else c.surfaceContainerLow,
        border = androidx.compose.foundation.BorderStroke(if (selected) 2.dp else 1.dp, if (selected) c.primary else c.outlineVariant.copy(alpha = .6f))) {
        Column(Modifier.padding(10.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.fillMaxWidth().height(56.dp), contentAlignment = Alignment.Center, content = preview)
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (selected) { Icon(Icons.Outlined.Check, null, Modifier.size(16.dp), tint = c.primary); Spacer(Modifier.width(4.dp)) }
                Text(label, style = MaterialTheme.typography.labelLarge, maxLines = 1)
            }
        }
    }
}

/** Slider with a title, the current value in a chip and optional start / end markers. */
@Composable
internal fun SettingsSlider(title: String, valueLabel: String, value: Float, range: ClosedFloatingPointRange<Float>, steps: Int,
                            start: (@Composable () -> Unit)? = null, end: (@Composable () -> Unit)? = null, onChange: (Float) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
            Surface(shape = CircleShape, color = MaterialTheme.colorScheme.primaryContainer) {
                Text(valueLabel, Modifier.padding(horizontal = 10.dp, vertical = 3.dp), style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.onPrimaryContainer, fontWeight = FontWeight.SemiBold)
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            start?.invoke()
            Slider(value, onChange, Modifier.weight(1f).padding(horizontal = if (start != null) 10.dp else 0.dp), valueRange = range, steps = steps)
            end?.invoke()
        }
    }
}
