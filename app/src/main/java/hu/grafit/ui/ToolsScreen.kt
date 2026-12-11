package hu.grafit.ui

import android.Manifest
import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.Alignment
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import hu.grafit.data.*
import hu.grafit.integrations.GoogleCalendarSync
import java.time.*
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

private val toolTitles = linkedMapOf("simulator" to "Mi lenne, ha?", "planner" to "Tanulási terv", "stats" to "Statisztikák",
    "calendar" to "Naptár", "accounts" to "Fiókok", "search" to "Keresés", "prep" to "Dolgozatfelkészülés", "widgets" to "Widgetek",
    "recap" to "A hónapod", "changes" to "Órarend-változások", "catchup" to "Hiányoztam",
    "workload" to "Terheléstérkép", "excuses" to "Igazoláskövető", "rooms" to "Teremkereső", "studentMode" to "Tanuló mód", "messages" to "Üzenetek")
private fun plain(value: String) = android.text.Html.fromHtml(value, android.text.Html.FROM_HTML_MODE_COMPACT).toString().trim()
internal fun toolTitle(key: String): String? = toolTitles[key]

private val toolIcons = mapOf("planner" to Icons.Outlined.Checklist, "prep" to Icons.Outlined.MenuBook, "catchup" to Icons.Outlined.History,
    "search" to Icons.Outlined.Search, "stats" to Icons.Outlined.BarChart, "excuses" to Icons.Outlined.Description,
    "calendar" to Icons.Outlined.CalendarMonth, "changes" to Icons.Outlined.SwapHoriz, "workload" to Icons.Outlined.Equalizer,
    "rooms" to Icons.Outlined.Place, "accounts" to Icons.Outlined.Group, "widgets" to Icons.Outlined.Widgets, "studentMode" to Icons.Outlined.Tune, "messages" to Icons.Outlined.MailOutline)
private val toolGroups = listOf("Tanulás" to listOf("planner", "prep", "catchup", "search"),
    "Jegyek és hiányzás" to listOf("stats", "excuses"),
    "Naptár és órarend" to listOf("calendar", "changes", "workload", "rooms"),
    "Egyéb" to listOf("messages", "studentMode", "accounts", "widgets"))

private val toolDescriptions = mapOf("planner" to "Saját feladatok, hétre bontva", "prep" to "Jegyzet és ellenőrzőpontok",
    "catchup" to "Ami a hiányzásod alatt történt", "search" to "Gyors keresés a mentett adatokban", "stats" to "Átlagok, eloszlás, hiányzás",
    "excuses" to "Hiányzások határidővel", "calendar" to "Órák, feladatok és export", "changes" to "Terem, tanár, időpont",
    "workload" to "Két hét terhelése egy nézetben", "rooms" to "Saját alaprajz, megjelölt termek", "accounts" to "Több KRÉTA-fiók egy helyen",
    "widgets" to "Kezdőképernyős kártyák", "studentMode" to "Ötös mód és egyéni jegyek", "messages" to "KRÉTA-postafiók és üzenetküldés")
private val huTools = Locale.forLanguageTag("hu-HU")
private val shortDay = DateTimeFormatter.ofPattern("MMM d.", huTools)

@Composable
internal fun ToolsScreen(vm: GrafitViewModel, tool: String?, onTool: (String?) -> Unit, onAddAccount: () -> Unit) {
    val activity = androidx.activity.compose.LocalActivity.current
    LaunchedEffect(Unit) { activity?.intent?.getStringExtra("tool")?.takeIf { it in toolTitles }?.let { onTool(it); activity.intent.removeExtra("tool") } }
    Column(Modifier.fillMaxSize()) {
        vm.toolsMessage?.let { message ->
            Surface(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp), shape = CircleShape, color = MaterialTheme.colorScheme.secondaryContainer) {
                Text(message, Modifier.padding(horizontal = 16.dp, vertical = 8.dp), style = MaterialTheme.typography.bodySmall)
            }
        }
        when (tool) {
            "studentMode" -> StudentModeScreen(vm)
            "messages" -> MessagesScreen(vm)
            "simulator" -> SimulatorScreen(vm)
            "planner" -> PlannerScreen(vm)
            "stats" -> StatisticsScreen(vm)
            "calendar" -> CalendarScreen(vm)
            "accounts" -> AccountsScreen(vm, onAddAccount)
            "search" -> SearchScreen(vm)
            "prep" -> PreparationScreen(vm)
            "widgets" -> WidgetSettings(vm)
            "recap" -> MonthlyRecapScreen(vm)
            "changes" -> TimetableChangesScreen(vm)
            "catchup" -> CatchUpScreen(vm)
            "workload" -> WorkloadScreen(vm)
            "excuses" -> ExcusesScreen(vm)
            "rooms" -> RoomFinderScreen(vm)
            else -> ToolPage(tag = "toolHub") {
                item {
                    Column(Modifier.padding(start = 4.dp, bottom = 2.dp)) {
                        Text("A te iskolai eszköztárad", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                        Text("Tanulás, jegyek, naptár és még sok más, egy helyen.", style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                item {
                    val c = MaterialTheme.colorScheme
                    Row(Modifier.fillMaxWidth().clip(MaterialTheme.shapes.extraLarge)
                        .background(androidx.compose.ui.graphics.Brush.linearGradient(listOf(c.primaryContainer, c.tertiaryContainer.copy(alpha = .7f))))
                        .clickable { onTool("recap") }.padding(20.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(48.dp).background(c.surface.copy(alpha = .7f), CircleShape), contentAlignment = Alignment.Center) {
                            Icon(Icons.Outlined.AutoAwesome, null, tint = c.primary)
                        }
                        Column(Modifier.weight(1f).padding(start = 16.dp)) {
                            Text("Havi összefoglaló", style = MaterialTheme.typography.labelMedium, color = c.onPrimaryContainer.copy(alpha = .8f))
                            Text(toolTitles.getValue("recap"), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold, color = c.onPrimaryContainer)
                        }
                        Icon(Icons.Outlined.ChevronRight, null, tint = c.onPrimaryContainer)
                    }
                }
                toolGroups.forEach { (group, keys) ->
                    item(key = "group:$group") { ToolLabel(group) }
                    keys.chunked(2).forEachIndexed { row, chunk ->
                        item(key = "row:$group:$row") {
                            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                chunk.forEach { key -> ToolTile(toolTitles.getValue(key), toolDescriptions[key].orEmpty(), toolIcons.getValue(key), Modifier.weight(1f).fillMaxHeight()) { onTool(key) } }
                                repeat(2 - chunk.size) { Spacer(Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ToolTile(title: String, description: String, icon: androidx.compose.ui.graphics.vector.ImageVector, modifier: Modifier, onClick: () -> Unit) {
    GrafitCard(modifier = modifier.heightIn(min = 112.dp), onClick = onClick) {
        Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Box(Modifier.size(40.dp).background(MaterialTheme.colorScheme.primaryContainer, MaterialTheme.shapes.medium), contentAlignment = Alignment.Center) {
                Icon(icon, null, Modifier.size(22.dp), tint = MaterialTheme.colorScheme.onPrimaryContainer)
            }
            Spacer(Modifier.height(2.dp))
            Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(description, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}

private fun formatAverage(value: Double?) = value?.let { "%.2f".format(huTools, it) } ?: "—"

@Composable
private fun PlannerScreen(vm: GrafitViewModel) {
    var week by rememberSaveable { mutableStateOf(today().toString()) }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    val monday = LocalDate.parse(week).let { it.minusDays((it.dayOfWeek.value - 1).toLong()) }
    val weekEntries = vm.study.entries.filter { it.kind != "checklist" && runCatching { LocalDate.parse(it.date) in monday..monday.plusDays(6) }.getOrDefault(false) }
    val done = weekEntries.count { it.done }
    ToolPage {
        item {
            ToolHero(Icons.Outlined.Checklist, if (weekEntries.isEmpty()) "Tiszta lap ezen a héten" else "$done / ${weekEntries.size} kész",
                "Saját feladatok, tanulás és események, a KRÉTA teendői mellett.") {
                if (weekEntries.isNotEmpty()) LinearProgressIndicator(progress = { done.toFloat() / weekEntries.size }, modifier = Modifier.fillMaxWidth().height(8.dp).clip(CircleShape),
                    trackColor = MaterialTheme.colorScheme.surface.copy(alpha = .6f))
            }
        }
        item {
            PeriodSwitcher("${monday.format(shortDay)} – ${monday.plusDays(6).format(shortDay)}",
                onPrevious = { week = monday.minusWeeks(1).toString() }, onNext = { week = monday.plusWeeks(1).toString() },
                onToday = { week = today().toString() }, previousLabel = "Előző hét", nextLabel = "Következő hét")
        }
        item {
            PillButton("Saját feladat / tanulás hozzáadása", { editor = newEntry(if (today() in monday..monday.plusDays(6)) today() else monday) },
                Modifier.fillMaxWidth(), icon = Icons.Outlined.Add)
        }
        (0L..6).forEach { offset ->
            val day = monday.plusDays(offset)
            val entries = vm.study.entries.filter { it.date == day.toString() && it.kind != "checklist" }.sortedBy { it.time }
            val school = vm.data?.tasks.orEmpty().filter { it.date == day.toString() && it.kind in setOf("Házi feladat", "Dolgozat") }
            item(key = "day:$day") {
                Row(Modifier.padding(start = 4.dp, top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(day.format(DateTimeFormatter.ofPattern("EEEE, MMM d.", huTools)).replaceFirstChar { it.uppercase(huTools) },
                        style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold,
                        color = if (day == today()) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface)
                    if (day == today()) { Spacer(Modifier.width(8.dp)); StatusChip("Ma") }
                }
            }
            if (entries.isEmpty() && school.isEmpty()) item(key = "empty:$day") {
                Text("Nincs saját terv.", Modifier.padding(start = 4.dp), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            items(entries, key = { it.id }) { entry -> EntryRow(entry, { vm.toggleEntry(entry.id) }, { editor = entry }) }
            items(school, key = { "school:${taskKey(it)}" }) { task ->
                ToolListItem(title = "${task.kind} · ${task.subject}", subtitle = plain(task.text),
                    icon = if (task.kind == "Dolgozat") Icons.Outlined.Quiz else Icons.Outlined.Assignment,
                    trailing = {
                        TextButton(onClick = { editor = newEntry(day).copy(title = "${task.kind}: ${task.subject}".take(160), subject = task.subject, notes = plain(task.text), kind = "study", examKey = if (task.kind == "Dolgozat") taskKey(task) else "") }) { Text("Tervezek") }
                    })
            }
        }
    }
    editor?.let { EntryEditor(it, { editor = null }, { vm.saveEntry(it); editor = null }, { vm.deleteEntry(it.id); editor = null }) }
}
private fun newEntry(day: LocalDate = today()) = StudyEntry(UUID.randomUUID().toString(), "", date = day.toString())
@Composable
private fun EntryRow(entry: StudyEntry, onToggle: () -> Unit, onEdit: () -> Unit) {
    ToolListItem(title = entry.title,
        subtitle = listOf(entry.time, entry.subject, "${entry.minutes} perc").filter { it.isNotBlank() }.joinToString(" · "),
        onClick = onEdit, leading = { Checkbox(entry.done, { onToggle() }) },
        trailing = { if (entry.subject.isNotBlank()) SubjectDot(entry.subject, Modifier.padding(start = 8.dp)) })
}
@Composable
internal fun EntryEditor(initial: StudyEntry, onDismiss: () -> Unit, onSave: (StudyEntry) -> Unit, onDelete: () -> Unit) {
    var title by remember(initial.id) { mutableStateOf(initial.title) }
    var subject by remember(initial.id) { mutableStateOf(initial.subject) }
    var date by remember(initial.id) { mutableStateOf(initial.date) }
    var time by remember(initial.id) { mutableStateOf(initial.time) }
    var minutes by remember(initial.id) { mutableStateOf(initial.minutes.toString()) }
    var notes by remember(initial.id) { mutableStateOf(initial.notes) }
    var kind by remember(initial.id) { mutableStateOf(initial.kind) }
    var reminder by remember(initial.id) { mutableIntStateOf(initial.reminder) }
    val context = androidx.compose.ui.platform.LocalContext.current
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { }
    val valid = title.isNotBlank() && runCatching { LocalDate.parse(date); if (time.isNotBlank()) LocalTime.parse(time); require(minutes.toInt() in 5..720) }.isSuccess
    AlertDialog(onDismissRequest = onDismiss, title = { Text("Saját terv") }, text = {
        Column(Modifier.heightIn(max = 460.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedTextField(title, { title = it.take(160) }, label = { Text("Cím") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(subject, { subject = it.take(120) }, label = { Text("Tantárgy (opcionális)") }, modifier = Modifier.fillMaxWidth())
            Row(Modifier.horizontalScroll(rememberScrollState())) { (listOf("task" to "Feladat", "study" to "Tanulás", "event" to "Esemény") + if (initial.examKey.isNotBlank()) listOf("checklist" to "Ellenőrzőpont") else emptyList()).forEach { (id, text) -> FilterChip(kind == id, { kind = id }, label = { Text(text) }) } }
            OutlinedTextField(date, { date = it }, label = { Text("Dátum: ÉÉÉÉ-HH-NN") }, singleLine = true)
            OutlinedTextField(time, { time = it }, label = { Text("Időpont: ÓÓ:PP (üres = egész nap)") }, singleLine = true)
            OutlinedTextField(minutes, { minutes = it.filter(Char::isDigit).take(3) }, label = { Text("Időtartam percben (5–720)") }, singleLine = true)
            OutlinedTextField(notes, { notes = it.take(12000) }, label = { Text("Jegyzet") }, minLines = 3)
            Text("Emlékeztető")
            Row(Modifier.horizontalScroll(rememberScrollState())) { listOf(-1 to "Nincs", 0 to "Kezdéskor", 15 to "15 perccel", 60 to "1 órával").forEach { (value, label) ->
                FilterChip(reminder == value, {
                    reminder = value
                    if (value >= 0 && Build.VERSION.SDK_INT >= 33 && !hu.grafit.notifications.SchoolNotifications.canNotify(context)) permission.launch(Manifest.permission.POST_NOTIFICATIONS)
                }, label = { Text(label) })
            } }
            Text("Az Android energiatakarékossága késleltetheti az emlékeztetőt. Időpont nélkül 08:00 az alap.", style = MaterialTheme.typography.bodySmall)
            TextButton(onClick = onDelete) { Text("Terv törlése") }
        }
    }, confirmButton = { TextButton(enabled = valid, onClick = { onSave(initial.copy(title = title.trim(), subject = subject.trim(), date = date, time = time, minutes = minutes.toInt(), kind = kind, notes = notes, reminder = reminder)) }) { Text("Mentés") } }, dismissButton = { TextButton(onClick = onDismiss) { Text("Mégse") } })
}

@Composable
private fun StatisticsScreen(vm: GrafitViewModel) {
    val data = vm.data ?: return
    var reveal by remember { mutableStateOf(!vm.appearance.hideGrades) }
    val groups = data.gradeSummaries().filter { average(it.grades) != null }.sortedByDescending { average(it.grades) }
    val c = MaterialTheme.colorScheme
    ToolPage {
        if (!reveal) item {
            ToolHero(Icons.Outlined.VisibilityOff, "A jegyeid el vannak rejtve", "A statisztikák megmutatják az átlagaidat.") {
                PillButton("Jegystatisztikák felfedése", { reveal = true })
            }
        } else {
            item {
                ToolHero(Icons.Outlined.BarChart, formatAverage(data.annualAverage()), "Éves átlag, tantárgyanként egyenlő súllyal") {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        groups.firstOrNull()?.let { StatusChip("Erősség: ${it.name}", c.surface.copy(alpha = .8f), c.onSurface) }
                        groups.lastOrNull()?.takeIf { groups.size > 1 }?.let { StatusChip("Fejlesztendő: ${it.name}", c.surface.copy(alpha = .8f), c.onSurface) }
                    }
                }
            }
            item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.Grade, "Jegyeloszlás")
                    val counts = (1..5).map { n -> data.grades.count { it.number == n && it.valueType == "Osztalyzat" } }
                    val max = counts.maxOrNull()?.coerceAtLeast(1) ?: 1
                    Row(Modifier.fillMaxWidth().height(128.dp), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Bottom) {
                        counts.forEachIndexed { i, count ->
                            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("$count", style = MaterialTheme.typography.labelMedium, color = c.onSurfaceVariant)
                                Box(Modifier.padding(vertical = 4.dp).fillMaxWidth().height((8 + 80f * count / max).dp)
                                    .clip(MaterialTheme.shapes.small).background(gradeAccent(i + 1) ?: c.primary))
                                Text("${i + 1}", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }
            item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.School, "Tantárgyi átlagok")
                    groups.forEach { StatisticBar(it.name, average(it.grades), "${it.grades.count { g -> g.number != null }} jegy", subject = true) }
                }
            }
            val months = monthlyGradeStats(data.grades)
            if (months.isNotEmpty()) item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.Timeline, "Havi súlyozott átlag")
                    months.forEach { month ->
                        val label = runCatching { YearMonth.parse(month.month).format(DateTimeFormatter.ofPattern("yyyy. MMMM", huTools)) }.getOrDefault(month.month)
                        StatisticBar(label, month.average, "${month.count} jegy")
                    }
                }
            }
        }
        item {
            ToolCard {
                ToolCardTitle(Icons.Outlined.EventBusy, "Hiányzások")
                Row(Modifier.fillMaxWidth()) {
                    listOf("Igazolt" to data.absences.count { it.state == "Igazolt" }, "Igazolatlan" to data.absences.count { it.state == "Igazolatlan" },
                        "Igazolásra vár" to data.absences.count { it.state == "Igazolando" }, "Késés" to data.absences.sumOf { it.minutes }).forEachIndexed { i, (label, value) ->
                        Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(if (i == 3) "$value p" else "$value", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold,
                                color = if (i == 1 && value > 0) c.error else c.onSurface)
                            Text(label, style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant, textAlign = TextAlign.Center)
                        }
                    }
                }
                data.absences.filter { it.date.length >= 7 }.groupBy { it.date.take(7) }.toSortedMap().forEach { (month, items) ->
                    Row(Modifier.fillMaxWidth()) {
                        Text(runCatching { YearMonth.parse(month).format(DateTimeFormatter.ofPattern("yyyy. MMMM", huTools)) }.getOrDefault(month),
                            Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
                        Text("${items.size} mulasztás · ${items.sumOf { it.minutes }} perc késés", style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
                    }
                }
            }
        }
    }
}
@Composable
private fun StatisticBar(title: String, value: Double?, detail: String, subject: Boolean = false) {
    val accent = value?.let { gradeAccent(kotlin.math.round(it).toInt()) } ?: MaterialTheme.colorScheme.primary
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (subject) SubjectDot(title, Modifier.padding(end = 8.dp))
            Text(title, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(detail, Modifier.padding(horizontal = 8.dp), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(formatAverage(value), style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
        }
        LinearProgressIndicator(progress = { ((value ?: 0.0) / 5.0).toFloat() }, modifier = Modifier.fillMaxWidth().height(8.dp).clip(CircleShape),
            color = accent, trackColor = MaterialTheme.colorScheme.surfaceContainerHighest)
    }
}

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun CalendarScreen(vm: GrafitViewModel) {
    var date by rememberSaveable { mutableStateOf(today().toString()) }
    var mode by rememberSaveable { mutableStateOf("month") }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    var detail by remember { mutableStateOf<CalendarItem?>(null) }
    var remove by remember { mutableStateOf(false) }
    val context = androidx.compose.ui.platform.LocalContext.current
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { vm.loadCalendars() }
    val selected = LocalDate.parse(date)
    val all = remember(vm.data, vm.study) { vm.data?.let { calendarItems(it, vm.study) }.orEmpty() }
    val c = MaterialTheme.colorScheme
    LaunchedEffect(Unit) { vm.loadCalendars() }
    ToolPage {
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("day" to "Nap", "week" to "Hét", "month" to "Hónap").forEach { (id, title) ->
                    FilterChip(mode == id, { mode = id }, label = { Text(title) }, shape = CircleShape, modifier = Modifier.weight(1f))
                }
            }
        }
        item {
            val label = when (mode) {
                "month" -> selected.format(DateTimeFormatter.ofPattern("yyyy. MMMM", huTools))
                "week" -> selected.minusDays((selected.dayOfWeek.value - 1).toLong()).let { "${it.format(shortDay)} – ${it.plusDays(6).format(shortDay)}" }
                else -> selected.format(DateTimeFormatter.ofPattern("yyyy. MMMM d., EEEE", huTools))
            }
            PeriodSwitcher(label, onPrevious = { date = when(mode) { "month" -> selected.minusMonths(1); "week" -> selected.minusWeeks(1); else -> selected.minusDays(1) }.toString() },
                onNext = { date = when(mode) { "month" -> selected.plusMonths(1); "week" -> selected.plusWeeks(1); else -> selected.plusDays(1) }.toString() },
                onToday = { date = today().toString() })
        }
        if (mode != "day") item {
            val first = if (mode == "month") selected.withDayOfMonth(1).let { it.minusDays((it.dayOfWeek.value - 1).toLong()) } else selected.minusDays((selected.dayOfWeek.value - 1).toLong())
            ToolCard {
                Row { listOf("H", "K", "Sze", "Cs", "P", "Szo", "V").forEach { Text(it, Modifier.weight(1f), style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant, textAlign = TextAlign.Center) } }
                repeat(if (mode == "month") 6 else 1) { week -> Row(Modifier.fillMaxWidth()) {
                    repeat(7) { weekday ->
                        val day = first.plusDays((week * 7 + weekday).toLong())
                        val hasEvents = all.any { it.start.toLocalDate() == day }
                        val isSelected = day == selected
                        Surface(onClick = { date = day.toString() }, modifier = Modifier.weight(1f).padding(2.dp), shape = CircleShape,
                            color = if (isSelected) c.primary else Color.Transparent,
                            border = if (day == today() && !isSelected) BorderStroke(1.dp, c.primary) else null) {
                            Column(Modifier.padding(vertical = 7.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(day.dayOfMonth.toString(), style = MaterialTheme.typography.bodyMedium,
                                    color = when { isSelected -> c.onPrimary; day.month != selected.month && mode == "month" -> c.onSurfaceVariant.copy(alpha = .5f); else -> c.onSurface })
                                Box(Modifier.padding(top = 2.dp).size(5.dp).background(if (hasEvents) (if (isSelected) c.onPrimary else c.primary) else Color.Transparent, CircleShape))
                            }
                        }
                    }
                } }
            }
        }
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                PillButton("Saját esemény", { editor = newEntry(selected).copy(kind = "event") }, Modifier.weight(1f), icon = Icons.Outlined.Add)
                PillButton("Hét letöltése", { vm.selectDate(selected) }, Modifier.weight(1f), icon = Icons.Outlined.Download,
                    enabled = !vm.busy && !vm.demo, tonal = true)
            }
        }
        val rangeStart = if (mode == "week") selected.minusDays((selected.dayOfWeek.value - 1).toLong()) else selected
        val rangeEnd = if (mode == "week") rangeStart.plusDays(7) else rangeStart.plusDays(1)
        val shown = all.filter { it.start.toLocalDate() >= rangeStart && it.start.toLocalDate() < rangeEnd }
        item { ToolLabel(if (mode == "week") "A hét eseményei" else selected.format(DateTimeFormatter.ofPattern("MMMM d., EEEE", huTools)).replaceFirstChar { it.uppercase(huTools) }) }
        if (shown.isEmpty()) item { ToolEmpty(Icons.Outlined.EventAvailable, "Erre az időszakra nincs mentett esemény.") }
        items(shown, key = { it.key }) { item ->
            ToolListItem(title = item.title,
                subtitle = "${if (mode == "week") item.start.toLocalDate().format(shortDay) + " · " else ""}${if (item.allDay) "Egész nap" else item.start.toLocalTime().toString()} · ${item.kind}",
                icon = when (item.kind) { "Órarend" -> Icons.Outlined.School; "Dolgozat" -> Icons.Outlined.Quiz; "Házi feladat" -> Icons.Outlined.Assignment; else -> Icons.Outlined.Event },
                onClick = { detail = item })
        }
        item { ToolNote("A naptár az elmentett órákat és feladatokat mutatja. Más hetek adatait a „Hét letöltése” gombbal kérheted le.") }
        item {
            ToolCard {
                ToolCardTitle(Icons.Outlined.Sync, "Google Naptár / készüléknaptár")
                if (vm.demo) Text("Bemutató módból nem exportálunk valódi naptárba.", style = MaterialTheme.typography.bodyMedium)
                Text("Válassz egy írható naptárat. Az Android Google-szinkronja továbbítja az eseményeket a felhőbe. A következő 90 nap mentett adatai egyirányúan frissülnek, más alkalmazás eseményeit nem módosítjuk.",
                    style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
                if (!GoogleCalendarSync.permitted(context)) PillButton("Naptárengedély kérése", { permission.launch(arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR)) }, Modifier.fillMaxWidth())
                else {
                    if (vm.calendars.isEmpty()) Text("Nem található írható naptár. Kapcsold be a Google Naptár szinkronját az Android fiókbeállításaiban.", style = MaterialTheme.typography.bodyMedium)
                    vm.calendars.forEach { calendar ->
                        Row(Modifier.fillMaxWidth().clip(MaterialTheme.shapes.medium).clickable { vm.updateStudy(vm.study.copy(calendarId = calendar.id, calendarSync = false)) },
                            verticalAlignment = Alignment.CenterVertically) {
                            RadioButton(vm.study.calendarId == calendar.id, { vm.updateStudy(vm.study.copy(calendarId = calendar.id, calendarSync = false)) })
                            Column(Modifier.weight(1f)) {
                                Text("${if (calendar.google) "Google · " else ""}${calendar.name}", style = MaterialTheme.typography.bodyMedium)
                                Text(calendar.account, style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
                            }
                        }
                    }
                    Text("Exportált kategóriák", style = MaterialTheme.typography.labelLarge, color = c.primary)
                    androidx.compose.foundation.layout.FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("Órarend", "Házi feladat", "Dolgozat", "Tanulás", "Saját feladat", "Saját esemény").forEach { kind ->
                            FilterChip(kind in vm.study.calendarKinds, { vm.updateStudy(vm.study.copy(calendarKinds = if (kind in vm.study.calendarKinds) vm.study.calendarKinds - kind else vm.study.calendarKinds + kind)) },
                                label = { Text(kind) }, shape = CircleShape)
                        }
                    }
                    SettingToggle("Automatikus export", vm.study.calendarSync, "Körülbelül 15 percenként a háttérben is") { enabled ->
                        vm.updateStudy(vm.study.copy(calendarSync = enabled && vm.study.calendarId >= 0 && !vm.demo))
                    }
                    PillButton("Szinkronizálás most", vm::refreshPersonalIntegrations, Modifier.fillMaxWidth(), icon = Icons.Outlined.Sync, enabled = vm.study.calendarSync, tonal = true)
                    TextButton(onClick = { remove = true }, enabled = vm.study.calendarId >= 0) { Text("Grafit-események eltávolítása ebből a naptárból") }
                }
            }
        }
    }
    detail?.let { item -> AlertDialog(onDismissRequest = { detail = null }, title = { Text(item.title) }, text = {
        Column(Modifier.heightIn(max = 400.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            val format = DateTimeFormatter.ofPattern("yyyy. MM. dd. HH:mm")
            StatusChip(item.kind)
            Text(if (item.allDay) "${item.start.toLocalDate()} · Egész nap" else "${item.start.format(format)} – ${item.end.format(format)}", color = c.primary)
            Text(if (item.key.startsWith("personal:")) item.notes else plain(item.notes))
            vm.study.entries.firstOrNull { "personal:${it.id}" == item.key }?.let { entry -> TextButton(onClick = { detail = null; editor = entry }) { Text("Szerkesztés") } }
        }
    }, confirmButton = { TextButton(onClick = { detail = null }) { Text("Bezárás") } }) }
    editor?.let { EntryEditor(it, { editor = null }, { vm.saveEntry(it); editor = null }, { vm.deleteEntry(it.id); editor = null }) }
    if (remove) AlertDialog(onDismissRequest = { remove = false }, title = { Text("Grafit-események törlése?") }, text = { Text("Csak az ehhez a Grafit-fiókhoz tartozó exportok törlődnek a kijelölt naptárból. Az automatikus export kikapcsol.") },
        confirmButton = { TextButton(onClick = { remove = false; vm.removeCalendarExports() }) { Text("Törlés") } }, dismissButton = { TextButton(onClick = { remove = false }) { Text("Mégse") } })
}

@Composable
private fun AccountsScreen(vm: GrafitViewModel, addAccount: () -> Unit) {
    var forget by remember { mutableStateOf<String?>(null) }
    val c = MaterialTheme.colorScheme
    ToolPage {
        item {
            ToolHero(Icons.Outlined.Group, "Mentett fiókok", "Minden fiók munkamenete külön, titkosítva marad a készüléken. Az értesítések és a widgetek az aktív fiókot használják.") {
                PillButton("Másik KRÉTA-fiók hozzáadása", addAccount, Modifier.fillMaxWidth(), icon = Icons.Outlined.PersonAdd, enabled = !vm.busy && !vm.profileBusy)
            }
        }
        if (vm.savedAccounts.isEmpty()) item { ToolEmpty(Icons.Outlined.Person, "Még nincs mentett fiók.") }
        items(vm.savedAccounts, key = { it.first }) { (key, name) ->
            val active = key == vm.activeAccount && !vm.demo
            ToolListItem(title = name, subtitle = key.substringBefore(':'),
                leading = {
                    Box(Modifier.size(40.dp).background(if (active) c.primary else c.secondaryContainer, CircleShape), contentAlignment = Alignment.Center) {
                        Text(name.trim().take(1).uppercase(), color = if (active) c.onPrimary else c.onSecondaryContainer, fontWeight = FontWeight.SemiBold)
                    }
                },
                trailing = {
                    if (active) StatusChip("Aktív", c.primaryContainer, c.onPrimaryContainer)
                    else Row {
                        TextButton(onClick = { vm.switchAccount(key) }, enabled = !vm.busy && !vm.profileBusy) { Text("Váltás") }
                        IconButton(onClick = { forget = key }, enabled = !vm.busy && !vm.profileBusy) { Icon(Icons.Outlined.Delete, "Elfelejtés") }
                    }
                })
        }
    }
    forget?.let { key -> AlertDialog(onDismissRequest = { forget = null }, title = { Text("Fiók elfelejtése?") }, text = { Text("A mentett munkamenet és gyorsítótár törlődik a fióklistából. A saját helyi profil és tanulási terv megmarad.") },
        confirmButton = { TextButton(onClick = { vm.forgetAccount(key); forget = null }) { Text("Elfelejtés") } }, dismissButton = { TextButton(onClick = { forget = null }) { Text("Mégse") } }) }
}

@Composable
private fun SearchScreen(vm: GrafitViewModel) {
    var query by rememberSaveable { mutableStateOf("") }
    val data = vm.data
    val study = vm.study
    val hidden = vm.appearance.hideGrades
    val hits by produceState<List<SearchHit>>(emptyList(), query, data, study, hidden) {
        kotlinx.coroutines.delay(120)
        value = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Default) { data?.let { searchSchool(it, study, query, hidden) }.orEmpty() }
    }
    var selected by remember { mutableStateOf<SearchHit?>(null) }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    ToolPage {
        item {
            OutlinedTextField(query, { query = it.take(200) }, modifier = Modifier.fillMaxWidth(), singleLine = true, shape = CircleShape,
                placeholder = { Text("Tantárgy, tanár, feladat, tananyag…") }, leadingIcon = { Icon(Icons.Outlined.Search, null) },
                trailingIcon = { if (query.isNotEmpty()) IconButton(onClick = { query = "" }) { Icon(Icons.Outlined.Close, "Keresés törlése") } })
        }
        if (query.isNotBlank() && hits.isNotEmpty()) item { ToolLabel("${hits.size} találat") }
        if (hits.isEmpty()) item {
            ToolEmpty(if (query.isBlank()) Icons.Outlined.ManageSearch else Icons.Outlined.SearchOff,
                if (query.isBlank()) "Írj be keresőkifejezést. Órákban, feladatokban, jegyekben és saját terveidben keresünk." else "Nincs találat a mentett adatokban.")
        }
        items(hits) { hit ->
            ToolListItem(title = if (hit.grade != null && hidden) hit.grade.subject else hit.title, subtitle = "${hit.kind} · ${hit.date}",
                icon = when { hit.grade != null -> Icons.Outlined.Grade; hit.lesson != null -> Icons.Outlined.School; hit.entry != null -> Icons.Outlined.Checklist
                    hit.task?.kind == "Dolgozat" -> Icons.Outlined.Quiz; else -> Icons.Outlined.Assignment },
                onClick = { selected = hit },
                supporting = { if (hit.body.isNotBlank()) Text(plain(hit.body), maxLines = 2, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodySmall) })
        }
        item { ToolNote("Helyi keresés a mentett adatokban. Elrejtett jegyeknél az értékek nem látszanak a találatokban.") }
    }
    selected?.let { hit -> when {
        hit.task != null -> MessageDetailDialog(hit.task) { selected = null }
        hit.lesson != null -> LessonDetailDialog(hit.lesson, vm.data?.tasks.orEmpty()) { selected = null }
        else -> AlertDialog(onDismissRequest = { selected = null }, title = { Text(if (hit.grade != null && vm.appearance.hideGrades) hit.grade.subject else hit.title) }, text = {
            Column(Modifier.heightIn(max = 400.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("${hit.kind} · ${hit.date}", color = MaterialTheme.colorScheme.primary); Text(if (hit.entry != null) hit.body else plain(hit.body))
                hit.entry?.let { entry -> TextButton(onClick = { editor = entry; selected = null }) { Text("Szerkesztés") } }
            }
        }, confirmButton = { TextButton(onClick = { selected = null }) { Text("Bezárás") } })
    } }
    editor?.let { EntryEditor(it, { editor = null }, { vm.saveEntry(it); editor = null }, { vm.deleteEntry(it.id); editor = null }) }
}

@Composable
private fun DateBadge(date: String) {
    val parsed = runCatching { LocalDate.parse(date.take(10)) }.getOrNull()
    val c = MaterialTheme.colorScheme
    Column(Modifier.size(48.dp).background(c.primaryContainer, MaterialTheme.shapes.medium), horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center) {
        Text(parsed?.dayOfMonth?.toString() ?: "—", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold, color = c.onPrimaryContainer)
        Text(parsed?.format(DateTimeFormatter.ofPattern("MMM", huTools))?.trimEnd('.') ?: "", style = MaterialTheme.typography.labelSmall, color = c.onPrimaryContainer)
    }
}

@Composable
private fun PreparationScreen(vm: GrafitViewModel) {
    var selected by remember { mutableStateOf<SchoolTask?>(null) }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    val exam = selected
    var note by remember(exam?.let(::taskKey)) { mutableStateOf(exam?.let { vm.study.examNotes[taskKey(it)] }.orEmpty()) }
    androidx.activity.compose.BackHandler(exam != null) { selected = null }
    ToolPage {
        if (exam == null) {
            val exams = vm.data?.tasks.orEmpty().filter { it.kind == "Dolgozat" }.sortedWith(compareBy<SchoolTask> { it.date < today().toString() }.thenBy { it.date })
            val upcoming = exams.count { it.date >= today().toString() }
            item { ToolHero(Icons.Outlined.MenuBook, if (upcoming == 0) "Nincs közelgő dolgozat" else "$upcoming közelgő dolgozat", "Jegyzet, ellenőrzőpontok és tanulási blokkok dolgozatonként.") }
            if (exams.isEmpty()) item { ToolEmpty(Icons.Outlined.Quiz, "Nincs letöltött bejelentett dolgozat. Saját felkészülést a Tanulási tervben is létrehozhatsz.") }
            items(exams) { task ->
                val days = runCatching { java.time.temporal.ChronoUnit.DAYS.between(today(), LocalDate.parse(task.date.take(10))) }.getOrNull()
                ToolListItem(title = task.subject, subtitle = plain(task.text), onClick = { selected = task }, leading = { DateBadge(task.date) },
                    trailing = {
                        when {
                            days == null || days < 0 -> StatusChip("Lezajlott", MaterialTheme.colorScheme.surfaceContainerHighest, MaterialTheme.colorScheme.onSurfaceVariant)
                            days == 0L -> StatusChip("Ma", MaterialTheme.colorScheme.errorContainer, MaterialTheme.colorScheme.onErrorContainer)
                            else -> StatusChip("$days nap")
                        }
                    })
            }
        } else {
            item { TextButton(onClick = { selected = null }) { Icon(Icons.AutoMirrored.Outlined.ArrowBack, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Dolgozatok") } }
            item { ToolHero(Icons.Outlined.Quiz, exam.subject, exam.date) { Text(plain(exam.text), color = MaterialTheme.colorScheme.onPrimaryContainer) } }
            item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.EditNote, "Saját jegyzet")
                    OutlinedTextField(note, { note = it.take(16000) }, placeholder = { Text("Mit kell átnézni?") }, minLines = 4, modifier = Modifier.fillMaxWidth(),
                        shape = MaterialTheme.shapes.medium)
                    PillButton("Jegyzet mentése", { vm.updateStudy(vm.study.copy(examNotes = vm.study.examNotes + (taskKey(exam) to note))) }, Modifier.fillMaxWidth(),
                        icon = Icons.Outlined.Save)
                }
            }
            item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.Checklist, "Teendők")
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        PillButton("Tanulási blokk", { editor = newEntry(runCatching { LocalDate.parse(exam.date) }.getOrDefault(today())).copy(title = "Felkészülés: ${exam.subject}", subject = exam.subject, kind = "study", examKey = taskKey(exam)) },
                            Modifier.weight(1f), icon = Icons.Outlined.Add, tonal = true)
                        PillButton("Ellenőrzőpont", { vm.saveEntry(newEntry(runCatching { LocalDate.parse(exam.date) }.getOrDefault(today())).copy(title = "Új ellenőrzőpont", subject = exam.subject, kind = "checklist", examKey = taskKey(exam))) },
                            Modifier.weight(1f), icon = Icons.Outlined.Flag, tonal = true)
                    }
                }
            }
            items(vm.study.entries.filter { it.examKey == taskKey(exam) }) { entry -> EntryRow(entry, { vm.toggleEntry(entry.id) }, { editor = entry }) }
            val end = runCatching { LocalDate.parse(exam.date) }.getOrDefault(today())
            val topics = vm.data?.lessons.orEmpty().filter { lesson ->
                val same = if (exam.subjectId != null && lesson.subjectId != null) exam.subjectId.substringBefore(',') == lesson.subjectId.substringBefore(',') else searchKey(exam.subject) == searchKey(lesson.subject)
                same && lesson.start.toLocalDate() in end.minusDays(30)..end && lesson.topic.isNotBlank()
            }.map { it.topic }.distinct()
            item {
                ToolCard {
                    ToolCardTitle(Icons.Outlined.MenuBook, "Tananyag az elmúlt 30 napból")
                    if (topics.isEmpty()) Text("Nincs ehhez a dolgozathoz letöltött tananyag.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    topics.forEach { topic ->
                        Row(verticalAlignment = Alignment.Top) {
                            Box(Modifier.padding(top = 7.dp).size(6.dp).background(MaterialTheme.colorScheme.primary, CircleShape))
                            Text(plain(topic), Modifier.padding(start = 10.dp), style = MaterialTheme.typography.bodyMedium)
                        }
                    }
                }
            }
        }
    }
    editor?.let { EntryEditor(it, { editor = null }, { vm.saveEntry(it); editor = null }, { vm.deleteEntry(it.id); editor = null }) }
}

@Composable
private fun WidgetSettings(vm: GrafitViewModel) {
    val context = androidx.compose.ui.platform.LocalContext.current
    val manager = android.appwidget.AppWidgetManager.getInstance(context)
    ToolPage {
        item { ToolHero(Icons.Outlined.Widgets, "Grafit a kezdőképernyőn", "Tartsd nyomva a kezdőképernyőt, válaszd a Widgetek menüt, majd a Grafitot. Innen egy koppintással is hozzáadhatod őket.") }
        item {
            ToolCard {
                ToolCardTitle(Icons.Outlined.Dashboard, "Elérhető widgetek")
                listOf(Triple("Mai órarend", Icons.Outlined.CalendarMonth, hu.grafit.widgets.GrafitWidget::class.java),
                    Triple("Következő tanóra", Icons.Outlined.Schedule, hu.grafit.widgets.NextClassWidget::class.java),
                    Triple("Feladatok", Icons.Outlined.Assignment, hu.grafit.widgets.HomeworkWidget::class.java),
                    Triple("Jegyek", Icons.Outlined.Grade, hu.grafit.widgets.GradesWidget::class.java)).forEach { (label, icon, cls) ->
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        ToolIconBadge(icon)
                        Text(label, Modifier.weight(1f).padding(start = 14.dp), style = MaterialTheme.typography.bodyLarge)
                        if (manager.isRequestPinAppWidgetSupported) FilledTonalButton(onClick = { manager.requestPinAppWidget(android.content.ComponentName(context, cls), null, null) }, shape = CircleShape) {
                            Text("Hozzáadás")
                        }
                    }
                }
            }
        }
        item {
            ToolCard {
                SettingToggle("Jegyek megjelenítése a widgeten", vm.study.widgetGrades) { vm.updateStudy(vm.study.copy(widgetGrades = it)) }
                PillButton("Widgetek frissítése", vm::refreshPersonalIntegrations, Modifier.fillMaxWidth(), icon = Icons.Outlined.Refresh, tonal = true)
            }
        }
        item { ToolNote("A widgetek az aktív fiók helyben mentett adatait mutatják. Hálózati szinkronhoz nyisd meg a Grafitot. Az Android az időszakos frissítést késleltetheti.") }
    }
}
