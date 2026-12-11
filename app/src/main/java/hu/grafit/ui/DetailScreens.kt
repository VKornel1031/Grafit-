package hu.grafit.ui

import android.content.Intent
import android.provider.Settings
import android.text.Html
import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import hu.grafit.MainActivity
import hu.grafit.data.*
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import java.util.UUID
import kotlin.math.roundToInt

/** What a tapped card opens full screen. */
internal sealed interface DetailTarget {
    data class TaskItem(val task: SchoolTask) : DetailTarget
    data class GradeItem(val grade: Grade) : DetailTarget
    data class LessonItem(val lesson: Lesson) : DetailTarget
}

/** Cards that can open full screen read this; null means fall back to their old dialog. */
internal val LocalDetailOpener = staticCompositionLocalOf<((DetailTarget, Rect) -> Unit)?> { null }

/** True when the user turned animations off in Android's developer or accessibility settings. */
@Composable
internal fun rememberReducedMotion(): Boolean {
    val context = LocalContext.current
    return remember(context) {
        runCatching { Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }.getOrDefault(false)
    }
}

private val emphasized = CubicBezierEasing(.2f, 0f, 0f, 1f)
private val emphasizedAccelerate = CubicBezierEasing(.3f, 0f, .8f, .15f)
private val hu = Locale.forLanguageTag("hu-HU")
private val dayFormat = DateTimeFormatter.ofPattern("MMM d., EEEE", hu)
private val timeFormat = DateTimeFormatter.ofPattern("HH:mm")

/** Remembers where a card sits on screen so the full-screen page can grow out of it. */
internal class DetailAnchor { var bounds: Rect = Rect.Zero }

@Composable
internal fun rememberDetailAnchor(): DetailAnchor = remember { DetailAnchor() }

internal fun Modifier.detailAnchor(anchor: DetailAnchor): Modifier = onGloballyPositioned { anchor.bounds = it.boundsInRoot() }

internal class DetailHostState {
    var target by mutableStateOf<DetailTarget?>(null)
    var origin by mutableStateOf(Rect.Zero)
    val progress = Animatable(0f)
    var back by mutableStateOf(0f)
}

/**
 * Container transform: the tapped card grows from its own bounds into a full-screen page,
 * and shrinks back on close or on the predictive back gesture.
 */
@Composable
internal fun DetailHost(state: DetailHostState, vm: GrafitViewModel, onSubject: (String) -> Unit,
                        onSimulator: (String) -> Unit, content: @Composable (Modifier) -> Unit) {
    val scope = rememberCoroutineScope()
    val reduced = rememberReducedMotion()
    val open: (DetailTarget, Rect) -> Unit = { target, origin ->
        state.target = target; state.origin = origin; state.back = 0f
        scope.launch {
            state.progress.snapTo(0f)
            if (reduced) state.progress.snapTo(1f) else state.progress.animateTo(1f, tween(450, easing = emphasized))
        }
    }
    fun close() {
        scope.launch {
            if (reduced) state.progress.snapTo(0f) else state.progress.animateTo(0f, tween(300, easing = emphasizedAccelerate))
            state.target = null; state.back = 0f
        }
    }
    val p = state.progress.value
    CompositionLocalProvider(LocalDetailOpener provides open) {
        var hostOffset by remember { mutableStateOf(Offset.Zero) }
        Box(Modifier.fillMaxSize().onGloballyPositioned { hostOffset = it.positionInRoot() }) {
            content(Modifier.graphicsLayer { val s = 1f - .06f * p; scaleX = s; scaleY = s })
            val target = state.target ?: return@Box
            PredictiveBackHandler(enabled = true) { events ->
                try {
                    events.collect { state.back = it.progress }
                    close()
                } catch (e: CancellationException) {
                    state.back = 0f
                    throw e
                }
            }
            val density = LocalDensity.current
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val fullW = constraints.maxWidth.toFloat()
                val fullH = constraints.maxHeight.toFloat()
                val o = state.origin.takeIf { it.width > 0f }?.translate(-hostOffset) ?: Rect(fullW * .1f, fullH * .4f, fullW * .9f, fullH * .5f)
                val left = o.left * (1 - p); val top = o.top * (1 - p)
                val width = o.width + (fullW - o.width) * p; val height = o.height + (fullH - o.height) * p
                val radius: Dp = 24.dp * (1 - p) + 28.dp * state.back
                Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = .32f * p)).pointerInput(Unit) { detectTapGestures { } })
                Box(Modifier.offset { IntOffset(left.roundToInt(), top.roundToInt()) }
                    .size(with(density) { width.toDp() }, with(density) { height.toDp() })
                    .graphicsLayer { val s = 1f - .1f * state.back; scaleX = s; scaleY = s }
                    .clip(RoundedCornerShape(radius)).background(MaterialTheme.colorScheme.background)) {
                    Box(Modifier.wrapContentSize(Alignment.TopStart, unbounded = true)
                        .size(with(density) { fullW.toDp() }, with(density) { fullH.toDp() })
                        .graphicsLayer { alpha = ((p - .2f) / .8f).coerceIn(0f, 1f) }) {
                        when (target) {
                            is DetailTarget.TaskItem -> TaskDetailScreen(vm, target.task, ::close)
                            is DetailTarget.GradeItem -> GradeDetailScreen(vm, target.grade, ::close,
                                onSimulator = { close(); onSimulator(it) }, onSubject = { close(); onSubject(it) })
                            is DetailTarget.LessonItem -> LessonDetailScreen(vm, target.lesson, ::close, onSubject = { close(); onSubject(it) })
                        }
                    }
                }
            }
        }
    }
}

// Shared layout: floating pill top bar, gradient hero, outlined cards, floating pill action bar.

@Composable
private fun DetailScaffold(title: String, onBack: () -> Unit, action: Triple<ImageVector, String, () -> Unit>?,
                           buttons: List<Pair<String, () -> Unit>>, content: @Composable ColumnScope.() -> Unit) {
    val c = MaterialTheme.colorScheme
    Box(Modifier.fillMaxSize().background(c.background)) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding()
            .padding(top = 76.dp, start = 16.dp, end = 16.dp, bottom = 120.dp).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(14.dp), content = content)
        Surface(Modifier.statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp).fillMaxWidth().height(56.dp),
            shape = CircleShape, color = c.surfaceContainer, shadowElevation = 3.dp) {
            Row(Modifier.padding(horizontal = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Outlined.ArrowBack, "Vissza") }
                Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                action?.let { (icon, label, run) -> IconButton(onClick = run) { Icon(icon, label) } }
            }
        }
        if (buttons.isNotEmpty()) Surface(Modifier.align(Alignment.BottomCenter).navigationBarsPadding()
            .padding(horizontal = 20.dp, vertical = 16.dp).fillMaxWidth().height(68.dp),
            shape = CircleShape, color = c.surfaceContainer, shadowElevation = 10.dp) {
            Row(Modifier.fillMaxSize().padding(8.dp), verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally)) {
                buttons.forEachIndexed { index, (label, run) ->
                    val primary = index == 0
                    Button(onClick = run, modifier = Modifier.weight(1f).fillMaxHeight(), shape = CircleShape,
                        contentPadding = PaddingValues(horizontal = 12.dp),
                        colors = if (primary) ButtonDefaults.buttonColors() else ButtonDefaults.filledTonalButtonColors()) {
                        // Centred even when a long label has to be shortened.
                        Text(label, Modifier.fillMaxWidth(), maxLines = 1, softWrap = false, textAlign = TextAlign.Center,
                            overflow = TextOverflow.Ellipsis, style = MaterialTheme.typography.labelLarge)
                    }
                }
            }
        }
    }
}

@Composable
private fun Hero(colors: List<Color>? = null, content: @Composable ColumnScope.() -> Unit) {
    val c = MaterialTheme.colorScheme
    val brush = Brush.linearGradient(colors ?: listOf(c.primaryContainer, c.tertiaryContainer.copy(alpha = .7f)))
    Column(Modifier.fillMaxWidth().clip(MaterialTheme.shapes.extraLarge).background(brush).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp), content = content)
}

@Composable
private fun DetailCard(modifier: Modifier = Modifier, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    GrafitCard(modifier.fillMaxWidth(), onClick = onClick) { Column(Modifier.padding(horizontal = 16.dp, vertical = 14.dp), content = content) }
}

@Composable
private fun Label(text: String) = Text(text, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
private fun Section(text: String) = Text(text, Modifier.padding(start = 4.dp, top = 4.dp), style = MaterialTheme.typography.titleSmall,
    color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.SemiBold)

@Composable
private fun InfoTiles(items: List<Pair<String, String>>, columns: Int = 2, onClick: Map<Int, () -> Unit> = emptyMap()) {
    items.chunked(columns).forEachIndexed { row, chunk ->
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            chunk.forEachIndexed { i, (label, value) ->
                DetailCard(Modifier.weight(1f), onClick = onClick[row * columns + i]) {
                    Label(label)
                    Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold, maxLines = 2)
                }
            }
            repeat(columns - chunk.size) { Spacer(Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun ItemList(rows: List<Triple<Color, String, String>>, onClick: (Int) -> Unit = {}) {
    GrafitCard(Modifier.fillMaxWidth()) {
        rows.forEachIndexed { index, (dot, title, subtitle) ->
            if (index > 0) HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = .5f))
            Row(Modifier.fillMaxWidth().clickable { onClick(index) }.padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(Modifier.size(10.dp).background(dot, CircleShape))
                Column(Modifier.weight(1f)) {
                    Text(title, style = MaterialTheme.typography.bodyLarge)
                    Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

private fun plain(text: String) = Html.fromHtml(text, Html.FROM_HTML_MODE_COMPACT).toString().trim()
private fun pretty(iso: String): String = runCatching { LocalDate.parse(iso.take(10)).format(dayFormat) }.getOrDefault(iso)
private fun relative(iso: String): String? = runCatching {
    when (val days = ChronoUnit.DAYS.between(today(), LocalDate.parse(iso.take(10)))) {
        0L -> "Mára"; 1L -> "Holnapra"; in 2L..6L -> "$days nap múlva"; in Long.MIN_VALUE..-1L -> "Lejárt"; else -> null
    }
}.getOrNull()
private fun sameSubject(a: String, aId: String?, b: String, bId: String?) = if (aId != null && bId != null) aId == bId else a == b

@Composable
private fun TaskDetailScreen(vm: GrafitViewModel, task: SchoolTask, onBack: () -> Unit) {
    val data = vm.data
    val c = MaterialTheme.colorScheme
    val key = "kreta:" + taskKey(task)
    val done = vm.study.entries.any { it.examKey == key && it.done }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    val homework = task.kind == "Házi feladat"
    val lesson = remember(data, task) {
        data?.lessons.orEmpty().firstOrNull { it.homeworkId != null && it.homeworkId == task.id }
            ?: data?.lessons.orEmpty().firstOrNull { sameSubject(it.subject, it.subjectId, task.subject, task.subjectId) && it.start.toLocalDate().toString() == task.assignedDate.take(10) }
    }
    val more = remember(data, task) {
        data?.tasks.orEmpty().filter { it !== task && it.id != task.id && it.subject.isNotBlank() && sameSubject(it.subject, it.subjectId, task.subject, task.subjectId) && it.date.take(10) >= today().toString() }
            .sortedBy { it.date }.take(3)
    }
    var opened by remember { mutableStateOf<SchoolTask?>(null) }
    DetailScaffold(task.kind.ifBlank { "Részletek" }, onBack, null, buttons = buildList {
        if (homework || task.kind == "Dolgozat") {
            add((if (done) "Kész ✓" else "Késznek jelölöm") to {
                val existing = vm.study.entries.firstOrNull { it.examKey == key }
                if (existing != null) vm.saveEntry(existing.copy(done = !existing.done))
                else vm.saveEntry(StudyEntry(UUID.randomUUID().toString(), "${task.kind}: ${task.subject}".take(160), task.subject,
                    date = task.date.take(10).ifBlank { today().toString() }, kind = "task", done = true, notes = plain(task.text).take(12000), examKey = key))
            })
            add("Tanulási tervbe" to {
                editor = StudyEntry(UUID.randomUUID().toString(), "${task.kind}: ${task.subject}".take(160), task.subject,
                    date = today().toString(), kind = "study", notes = plain(task.text).take(12000), examKey = if (task.kind == "Dolgozat") taskKey(task) else "")
            })
        }
    }) {
        Hero {
            Text(task.kind.uppercase(hu), style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
            Text(task.subject.ifBlank { task.kind }, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Medium)
            if (task.date.isNotBlank()) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                relative(task.date)?.takeIf { homework || task.kind == "Dolgozat" }?.let {
                    Text(it, Modifier.background(c.primary, CircleShape).padding(horizontal = 12.dp, vertical = 6.dp),
                        color = c.onPrimary, style = MaterialTheme.typography.labelLarge)
                }
                Text(pretty(task.date), style = MaterialTheme.typography.bodyLarge)
            }
        }
        InfoTiles(listOfNotNull(task.assignedDate.takeIf { it.isNotBlank() }?.let { "Feladva" to pretty(it) },
            task.teacher.takeIf { it.isNotBlank() }?.let { (if (task.kind in setOf("Faliújság", "Feljegyzés")) "Készítette" else "Tanár") to it }))
        DetailCard {
            Label(if (homework) "A feladat" else "Részletek")
            Spacer(Modifier.height(6.dp))
            SelectionContainer { Text(plain(task.text).ifBlank { "Nincs megadott szöveg." }, style = MaterialTheme.typography.bodyLarge) }
        }
        lesson?.let {
            DetailCard {
                Label("Ezen az órán kaptad")
                Text("${it.subject} · ${it.start.format(dayFormat)} · ${it.start.format(timeFormat)}" + if (it.room.isNotBlank()) " · ${it.room}" else "",
                    style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.Medium)
                if (it.topic.isNotBlank()) Text("Tananyag: ${plain(it.topic)}", style = MaterialTheme.typography.bodyMedium, color = c.onSurfaceVariant)
            }
        }
        if (more.isNotEmpty()) {
            Section("${task.subject} – még")
            ItemList(more.map { Triple(if (it.kind == "Dolgozat") c.error else c.primary, plain(it.text).lineSequence().firstOrNull().orEmpty().ifBlank { it.kind }.take(80),
                "${it.kind} · ${pretty(it.date)}") }) { opened = more[it] }
        }
    }
    editor?.let { EntryEditor(it, { editor = null }, { entry -> vm.saveEntry(entry); editor = null }, { editor = null }) }
    opened?.let { MessageDetailDialog(it) { opened = null } }
}

@Composable
private fun GradeDetailScreen(vm: GrafitViewModel, originalGrade: Grade, onBack: () -> Unit, onSimulator: (String) -> Unit, onSubject: (String) -> Unit) {
    val data = vm.data
    val grade = data?.grades?.firstOrNull { it.id == originalGrade.id } ?: originalGrade
    val c = MaterialTheme.colorScheme
    var hidden by remember { mutableStateOf(false) }
    val subjectGrades = remember(data, grade) { data?.grades.orEmpty().filter { sameSubject(it.subject, it.subjectId, grade.subject, grade.subjectId) }.sortedBy { it.date } }
    val before = remember(subjectGrades) { average(subjectGrades.filterNot { it.id == grade.id })?.let(::roundedGradeAverage) }
    val after = remember(subjectGrades) { average(subjectGrades)?.let(::roundedGradeAverage) }
    val yearBefore = remember(data) { annualAverage(data?.grades.orEmpty().filterNot { it.id == grade.id })?.let(::roundedGradeAverage) }
    val yearAfter = remember(data) { annualAverage(data?.grades.orEmpty())?.let(::roundedGradeAverage) }
    val rolled by animateFloatAsState((after ?: 0.0).toFloat(), tween(900, delayMillis = 300, easing = emphasized), label = "averageRoll")
    fun fmt(v: Double?) = v?.let { "%.2f".format(hu, it) } ?: "—"
    val accent = gradeAccent(grade.number) ?: c.primary
    DetailScaffold("Jegy", onBack, Triple(if (hidden) Icons.Outlined.Visibility else Icons.Outlined.VisibilityOff,
        if (hidden) "Jegy mutatása" else "Jegy elrejtése", { hidden = !hidden }),
        buttons = listOf("Mi lenne, ha?" to { onSimulator(grade.subject) }, "Tantárgy oldala" to { onSubject(grade.subject) })) {
        if (vm.studentMode.mode != StudentMode.Original) Text("${vm.studentMode.mode.title} · helyi nézet", style = MaterialTheme.typography.labelMedium, color = c.primary)
        Hero(listOf(gradeContainer(grade.number), c.primaryContainer.copy(alpha = .7f))) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Box(Modifier.size(80.dp).background(accent, CircleShape), contentAlignment = Alignment.Center) {
                    Text(if (hidden) "•" else grade.value, color = contrastColor(accent), style = MaterialTheme.typography.displaySmall, fontWeight = FontWeight.SemiBold)
                }
                Column {
                    Text(grade.type.ifBlank { "Értékelés" }.uppercase(hu), style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
                    Text(grade.subject, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Medium)
                    if (grade.topic.isNotBlank()) Text(grade.topic, style = MaterialTheme.typography.bodyMedium)
                }
            }
        }
        InfoTiles(listOfNotNull("Súly" to "${grade.weight}%", "Dátum" to pretty(grade.date),
            grade.teacher.takeIf { it.isNotBlank() }?.let { "Tanár" to it }))
        if (!hidden && after != null) DetailCard {
            Label("Ennyit változott a tantárgyi átlagod")
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("${fmt(before)} → ${fmt(rolled.toDouble())}", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                if (before != null) {
                    val diff = after - before
                    Text((if (diff >= 0) "+" else "") + "%.2f".format(hu, diff), Modifier.background(if (diff >= 0) c.secondaryContainer else c.errorContainer, MaterialTheme.shapes.small)
                        .padding(horizontal = 8.dp, vertical = 2.dp), color = if (diff >= 0) c.onSecondaryContainer else c.onErrorContainer, fontWeight = FontWeight.SemiBold)
                }
            }
            if (yearAfter != null) Text("Éves átlag: ${fmt(yearBefore)} → ${fmt(yearAfter)}", style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
        }
        val chart = subjectGrades.filter { it.number != null }.takeLast(8)
        if (!hidden && chart.size > 1) DetailCard {
            Label("${grade.subject} jegyek alakulása")
            Row(Modifier.fillMaxWidth().height(72.dp).padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
                chart.forEach { g ->
                    Box(Modifier.weight(1f).fillMaxHeight((g.number ?: 1) / 5f).clip(RoundedCornerShape(8.dp))
                        .background(if (g.id == grade.id) accent else c.outlineVariant))
                }
            }
        }
        val others = subjectGrades.filter { it.id != grade.id }.sortedByDescending { it.date }.take(3)
        if (!hidden && others.isNotEmpty()) {
            Section("Többi ${grade.subject} jegyed")
            ItemList(others.map { Triple(gradeAccent(it.number) ?: c.primary, it.topic.ifBlank { it.type.ifBlank { "Értékelés" } }, "${it.value} · ${pretty(it.date)} · ${it.weight}%") })
        }
    }
}

@Composable
private fun LessonDetailScreen(vm: GrafitViewModel, lesson: Lesson, onBack: () -> Unit, onSubject: (String) -> Unit) {
    val data = vm.data
    val c = MaterialTheme.colorScheme
    val context = LocalContext.current
    val tasks = data?.tasks.orEmpty()
    val assignments = remember(lesson, tasks) { assignmentsForLesson(lesson, tasks) }
    val linked = assignments.linkedHomework + assignments.dueThatDay
    val exams = remember(tasks, lesson) { tasks.filter { it.kind == "Dolgozat" && sameSubject(it.subject, it.subjectId, lesson.subject, lesson.subjectId) && it.date.take(10) >= today().toString() }.sortedBy { it.date }.take(2) }
    val now by produceState(LocalDateTime.now(schoolZone)) { while (true) { value = LocalDateTime.now(schoolZone); kotlinx.coroutines.delay(30_000) } }
    val ongoing = now >= lesson.start && now < lesson.end
    val next = remember(data, lesson) { data?.lessons.orEmpty().filter { it.start >= lesson.end && it.hasSubject }.minByOrNull { it.start } }
    val nextSame = remember(data, lesson) { data?.lessons.orEmpty().filter { it.start > lesson.end && sameSubject(it.subject, it.subjectId, lesson.subject, lesson.subjectId) }.minByOrNull { it.start } }
    val subjectGrades = remember(data, lesson) { data?.grades.orEmpty().filter { sameSubject(it.subject, it.subjectId, lesson.subject, lesson.subjectId) } }
    val absences = remember(data, lesson) { data?.absences.orEmpty().count { it.subject == lesson.subject } }
    var opened by remember { mutableStateOf<SchoolTask?>(null) }
    var editor by remember { mutableStateOf<StudyEntry?>(null) }
    fun openRoom() = context.startActivity(Intent(context, MainActivity::class.java)
        .putExtra("tool", "rooms").putExtra("room", lesson.room)
        .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP))
    DetailScaffold("Tanóra", onBack, if (lesson.room.isNotBlank()) Triple(Icons.Outlined.Place, "Terem a térképen", ::openRoom) else null,
        buttons = listOf("Tantárgy jegyei" to { onSubject(lesson.subject) }, "Jegyzet az órához" to {
            editor = StudyEntry(UUID.randomUUID().toString(), "Jegyzet: ${lesson.subject}".take(160), lesson.subject,
                date = lesson.start.toLocalDate().toString(), kind = "study")
        })) {
        Hero {
            Text(if (ongoing) "MOST TART" else lesson.start.format(dayFormat).uppercase(hu), style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
            Text(lesson.subject, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Medium)
            Text("${lesson.start.format(timeFormat)}–${lesson.end.format(timeFormat)}", style = MaterialTheme.typography.bodyLarge)
            if (ongoing) {
                val total = java.time.Duration.between(lesson.start, lesson.end).seconds.coerceAtLeast(1)
                val passed = java.time.Duration.between(lesson.start, now).seconds
                LinearProgressIndicator(progress = { (passed.toFloat() / total).coerceIn(0f, 1f) }, modifier = Modifier.fillMaxWidth().padding(top = 8.dp))
                Text("${java.time.Duration.between(now, lesson.end).toMinutes().coerceAtLeast(0)} perc van hátra" +
                    (next?.let { " · következő: ${it.subject}" + if (it.room.isNotBlank()) ", ${it.room}" else "" } ?: ""), style = MaterialTheme.typography.labelMedium)
            }
            if (lesson.state == "Elmaradt") Text("Elmaradt tanóra", color = c.error, fontWeight = FontWeight.SemiBold)
        }
        InfoTiles(listOfNotNull(lesson.room.takeIf { it.isNotBlank() }?.let { "Terem · térképen" to "$it ›" },
            lesson.teacher.takeIf { it.isNotBlank() }?.let { "Tanár" to it },
            lesson.state.takeIf { it.isNotBlank() && it != "Elmaradt" }?.let { "Állapot" to it }),
            onClick = if (lesson.room.isNotBlank()) mapOf(0 to ::openRoom) else emptyMap())
        DetailCard {
            Label("Tananyag")
            SelectionContainer { Text(plain(lesson.topic).ifBlank { "Nincs megadott tananyag." }, style = MaterialTheme.typography.bodyLarge) }
        }
        val items = linked + exams.filterNot { e -> linked.any { it.id == e.id } }
        if (items.isNotEmpty() || assignments.missingLinkedHomework) {
            Section("Ehhez az órához")
            if (assignments.missingLinkedHomework) Text("A KRÉTA feladatot jelöl ehhez az órához, de a részletei még nem töltődtek le.",
                style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
            if (items.isNotEmpty()) ItemList(items.map { Triple(if (it.kind == "Dolgozat") c.error else c.primary,
                plain(it.text).lineSequence().firstOrNull().orEmpty().ifBlank { it.kind }.take(80), "${it.kind} · ${pretty(it.date)}") }) { opened = items[it] }
        }
        Section("${lesson.subject} röviden")
        InfoTiles(listOf("Átlag" to (if (vm.appearance.hideGrades) "••" else average(subjectGrades)?.let { "%.2f".format(hu, roundedGradeAverage(it)) } ?: "—"),
            "Hiányzás" to "$absences", "Következő" to (nextSame?.start?.format(DateTimeFormatter.ofPattern("EEE HH:mm", hu)) ?: "—")), columns = 3)
    }
    opened?.let { MessageDetailDialog(it) { opened = null } }
    editor?.let { EntryEditor(it, { editor = null }, { entry -> vm.saveEntry(entry); editor = null }, { editor = null }) }
}
