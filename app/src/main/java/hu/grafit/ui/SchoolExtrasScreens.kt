package hu.grafit.ui

import android.Manifest
import android.os.Build
import android.text.Html
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import hu.grafit.data.*
import java.time.*
import java.time.format.DateTimeFormatter
import java.util.Locale

internal fun extrasPlain(text: String) = Html.fromHtml(text, Html.FROM_HTML_MODE_COMPACT).toString().trim()
internal fun extraDate(date: LocalDate) = date.format(DateTimeFormatter.ofPattern("MMM d., EEEE", Locale.forLanguageTag("hu-HU")))
private val extrasHu = Locale.forLanguageTag("hu-HU")
private val extrasShort = DateTimeFormatter.ofPattern("MMM d.", extrasHu)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun ExtraDateButton(label: String, date: LocalDate, onChange: (LocalDate) -> Unit, modifier: Modifier = Modifier) {
    var open by remember { mutableStateOf(false) }
    OutlinedButton(onClick = { open = true }, modifier = modifier, shape = CircleShape, contentPadding = PaddingValues(horizontal = 14.dp, vertical = 10.dp)) {
        Icon(Icons.Outlined.Event, null, Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Column {
            Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(date.format(extrasShort), style = MaterialTheme.typography.labelLarge, maxLines = 1)
        }
    }
    if (open) {
        val state = rememberDatePickerState(initialSelectedDateMillis = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli())
        DatePickerDialog(onDismissRequest = { open = false }, confirmButton = {
            TextButton(onClick = { state.selectedDateMillis?.let { onChange(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) }; open = false }) { Text("Kiválasztás") }
        }, dismissButton = { TextButton(onClick = { open = false }) { Text("Mégse") } }) { DatePicker(state) }
    }
}

@Composable
internal fun TimetableChangesScreen(vm: GrafitViewModel) {
    val context = LocalContext.current
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { }
    val changes = vm.data?.lessonChanges.orEmpty().sortedByDescending { it.detectedAt }
    ToolPage {
        item {
            ToolHero(Icons.Outlined.SwapHoriz, if (changes.isEmpty()) "Nincs változás" else "${changes.size} észlelt változás",
                "Terem, tanár, időpont, elmaradt és új órák a már letöltött napokon.")
        }
        item {
            ToolCard {
                SettingToggle("Értesítés az új változásokról", vm.extras.changesNotify, "A meglévő szinkronok alapján, új lekérés nélkül") { enabled ->
                    vm.updateExtras(vm.extras.copy(changesNotify = enabled, notifiedChanges = vm.data?.lessonChanges.orEmpty().map { it.id }.toSet()))
                    if (enabled) {
                        if (!vm.notificationOptions.enabled) vm.configureNotifications(vm.notificationOptions.copy(enabled = true, categories = emptySet()))
                        if (Build.VERSION.SDK_INT >= 33 && !hu.grafit.notifications.SchoolNotifications.canNotify(context)) permission.launch(Manifest.permission.POST_NOTIFICATIONS)
                    }
                }
            }
        }
        if (changes.isEmpty()) item { ToolEmpty(Icons.Outlined.EventAvailable, "Még nincs észlelt változás. A következő sikeres letöltést a korábban mentett órarendhez hasonlítjuk.") }
        items(changes, key = { it.id }) { change ->
            ToolListItem(title = change.subject, subtitle = change.date,
                leading = { ToolIconBadge(Icons.Outlined.SwapHoriz, MaterialTheme.colorScheme.tertiaryContainer, MaterialTheme.colorScheme.onTertiaryContainer) },
                trailing = { SubjectDot(change.subject, Modifier.padding(start = 8.dp)) },
                supporting = {
                    Text(change.details, style = MaterialTheme.typography.bodyMedium)
                    Text("Észlelve: " + Instant.ofEpochMilli(change.detectedAt).atZone(schoolZone).format(DateTimeFormatter.ofPattern("MM.dd. HH:mm")),
                        style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                })
        }
        item { ToolNote("Az első letöltés alapállapotot hoz létre. A változásokat az indításkori, kézi vagy kiválasztott heti szinkron észleli.") }
    }
}

@Composable
internal fun CatchUpScreen(vm: GrafitViewModel) {
    var from by rememberSaveable { mutableStateOf(today().minusDays(7).toString()) }
    var to by rememberSaveable { mutableStateOf(today().toString()) }
    var task by remember { mutableStateOf<SchoolTask?>(null) }
    var lesson by remember { mutableStateOf<Lesson?>(null) }
    val start = LocalDate.parse(from); val end = LocalDate.parse(to)
    val valid = end >= start && end <= start.plusDays(30)
    val data = vm.data
    val records = remember(data, from, to) { if (valid && data != null) catchUpItems(data, start, end, today()) else emptyList() }
    val done = records.count { it.key in vm.extras.catchUpDone }
    ToolPage {
        item {
            ToolHero(Icons.Outlined.History, if (records.isEmpty()) "Pótlás" else "$done / ${records.size} pótolva",
                "A kimaradt tananyag, a határidők és a következő két hét dolgozatai egy helyen.") {
                if (records.isNotEmpty()) LinearProgressIndicator(progress = { done.toFloat() / records.size }, modifier = Modifier.fillMaxWidth().height(8.dp).clip(CircleShape),
                    trackColor = MaterialTheme.colorScheme.surface.copy(alpha = .6f))
            }
        }
        item {
            ToolCard {
                ToolCardTitle(Icons.Outlined.DateRange, "Időszak")
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ExtraDateButton("Ettől", start, { from = it.toString() }, Modifier.weight(1f))
                    ExtraDateButton("Eddig", end, { to = it.toString() }, Modifier.weight(1f))
                }
                if (!valid) Text("Válassz legfeljebb 31 napos, növekvő időszakot.", color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    PillButton("Kezdő hét", { vm.selectDate(start) }, Modifier.weight(1f), icon = Icons.Outlined.Download, enabled = !vm.busy && !vm.demo, tonal = true)
                    if (start.minusDays(start.dayOfWeek.value.toLong() - 1) != end.minusDays(end.dayOfWeek.value.toLong() - 1))
                        PillButton("Záró hét", { vm.selectDate(end) }, Modifier.weight(1f), icon = Icons.Outlined.Download, enabled = !vm.busy && !vm.demo, tonal = true)
                }
            }
        }
        if (valid && records.isEmpty()) item { ToolEmpty(Icons.Outlined.TaskAlt, "Nincs mentett tananyag vagy feladat erre az időszakra.") }
        items(records, key = { it.key }) { item ->
            val checked = item.key in vm.extras.catchUpDone
            val planned = vm.study.entries.any { it.id == "catchup:${item.key}" }
            ToolCard(onClick = { task = item.task; lesson = item.lesson }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(checked, { isDone -> vm.updateExtras(vm.extras.copy(catchUpDone = if (isDone) vm.extras.catchUpDone + item.key else vm.extras.catchUpDone - item.key)) })
                    Column(Modifier.weight(1f)) {
                        Text(item.title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
                        Text(item.date, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    (item.lesson?.subject ?: item.task?.subject)?.let { SubjectDot(it) }
                }
                if (item.notes.isNotBlank()) Text(extrasPlain(item.notes), maxLines = 4, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodyMedium)
                FilledTonalButton(onClick = {
                    vm.saveEntry(StudyEntry("catchup:${item.key}", "Pótlás: ${item.title}".take(160), item.lesson?.subject ?: item.task?.subject.orEmpty(),
                        today().toString(), kind = "study", notes = extrasPlain(item.notes)))
                }, enabled = !planned, shape = CircleShape) {
                    Icon(if (planned) Icons.Outlined.Check else Icons.Outlined.Add, null, Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(if (planned) "Tanulási tervhez adva" else "Tanulási tervhez adom")
                }
            }
        }
        item { ToolNote("Csak a mentett órák és feladatok látszanak. Hosszabb időszaknál a köztes heteket az Órarendben töltheted le. A pipa a saját pótlásodat követi.") }
    }
    task?.let { MessageDetailDialog(it) { task = null } }
    lesson?.let { LessonDetailDialog(it, vm.data?.tasks.orEmpty()) { lesson = null } }
}

@Composable
internal fun WorkloadScreen(vm: GrafitViewModel) {
    var from by rememberSaveable { mutableStateOf(today().toString()) }
    var chosen by rememberSaveable { mutableStateOf(today().toString()) }
    var task by remember { mutableStateOf<SchoolTask?>(null) }
    var lesson by remember { mutableStateOf<Lesson?>(null) }
    var entry by remember { mutableStateOf<StudyEntry?>(null) }
    val start = LocalDate.parse(from)
    val days = remember(vm.data, vm.study, from) { vm.data?.let { workload(it, vm.study, start) }.orEmpty() }
    val selected = days.firstOrNull { it.date.toString() == chosen }
    val c = MaterialTheme.colorScheme
    fun levelColor(score: Int) = when { score >= 16 -> c.errorContainer; score >= 8 -> c.primaryContainer; score > 0 -> c.secondaryContainer; else -> c.surfaceContainerLow }
    ToolPage {
        item {
            ToolHero(Icons.Outlined.Equalizer, "Terheléstérkép", "Két hét órái, házi feladatai, dolgozatai és saját tervei egy nézetben. Koppints egy napra a részletekért.")
        }
        item {
            PeriodSwitcher("${start.format(extrasShort)} – ${start.plusDays(13).format(extrasShort)}",
                onPrevious = { from = start.minusDays(14).toString(); chosen = from }, onNext = { from = start.plusDays(14).toString(); chosen = from },
                onToday = { from = today().toString(); chosen = from })
        }
        item {
            ToolCard {
                days.chunked(7).forEach { week ->
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        week.forEach { day ->
                            Surface(onClick = { chosen = day.date.toString() }, modifier = Modifier.weight(1f), shape = MaterialTheme.shapes.medium, color = levelColor(day.score),
                                border = if (chosen == day.date.toString()) BorderStroke(2.dp, c.primary) else null) {
                                Column(Modifier.padding(vertical = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                                    Text(day.date.format(DateTimeFormatter.ofPattern("EEEEE", extrasHu)), style = MaterialTheme.typography.labelSmall)
                                    Text("${day.date.dayOfMonth}", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                                    Text("${day.score} p", style = MaterialTheme.typography.labelSmall)
                                }
                            }
                        }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    listOf("Könnyű" to 1, "Közepes" to 8, "Sűrű" to 16).forEach { (label, score) ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.size(12.dp).background(levelColor(score), CircleShape))
                            Text(label, Modifier.padding(start = 4.dp), style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant)
                        }
                    }
                }
            }
        }
        selected?.let { day ->
            item {
                ToolCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(extraDate(day.date).replaceFirstChar { it.uppercase(extrasHu) }, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                        StatusChip(day.level, levelColor(day.score), c.onSurface)
                    }
                    Row(Modifier.fillMaxWidth()) {
                        listOf("óra" to day.lessons, "házi" to day.homework, "dolgozat" to day.tests, "saját" to day.personal).forEach { (label, value) ->
                            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                                Text("$value", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
                                Text(label, style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant)
                            }
                        }
                    }
                    PillButton("Kijelölt hét betöltése", { vm.selectDate(day.date) }, Modifier.fillMaxWidth(), icon = Icons.Outlined.Download, enabled = !vm.busy && !vm.demo, tonal = true)
                }
            }
            if (day.items.isEmpty()) item { ToolEmpty(Icons.Outlined.EventAvailable, "Nincs mentett esemény.") }
            items(day.items, key = { it.key }) { item ->
                ToolListItem(title = item.title, subtitle = "${item.kind} · ${if (item.allDay) "Egész nap" else item.start.toLocalTime()}",
                    icon = when (item.kind) { "Órarend" -> Icons.Outlined.School; "Dolgozat" -> Icons.Outlined.Quiz; "Házi feladat" -> Icons.Outlined.Assignment; else -> Icons.Outlined.Event },
                    onClick = {
                        entry = vm.study.entries.firstOrNull { "personal:${it.id}" == item.key }
                        task = vm.data?.tasks?.firstOrNull { "school:${it.kind}:${taskKey(it)}" == item.key }
                        lesson = vm.data?.lessons?.firstOrNull { "lesson:${it.id}" == item.key }
                    },
                    supporting = { if (item.notes.isNotBlank()) Text(extrasPlain(item.notes), maxLines = 2, overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.bodySmall) })
            }
        }
        item { ToolNote("1 óra = 1 pont, házi vagy saját terv = 2 pont, dolgozat = 4 pont. 8 ponttól közepes, 16-tól sűrű nap. A hiányzó órarendi adatok miatt az üres nap nem feltétlenül szabadnap.") }
    }
    entry?.let { EntryEditor(it, { entry = null }, { vm.saveEntry(it); entry = null }, { vm.deleteEntry(it.id); entry = null }) }
    task?.let { MessageDetailDialog(it) { task = null } }
    lesson?.let { LessonDetailDialog(it, vm.data?.tasks.orEmpty()) { lesson = null } }
}
