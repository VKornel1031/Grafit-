package hu.grafit.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.material.icons.automirrored.outlined.ArrowForward
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import hu.grafit.data.*
import java.util.Locale

private val huLocale = Locale.forLanguageTag("hu-HU")
private fun avg(value: Double?) = value?.let { "%.2f".format(huLocale, roundedGradeAverage(it)) } ?: "—"
private val weightPresets = listOf(50, 100, 200, 300)

/** "Mi lenne, ha?": try out grades on this device only, in the app's own card style. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
internal fun SimulatorScreen(vm: GrafitViewModel, initialSubject: String? = null) {
    val data = vm.data ?: return
    val c = MaterialTheme.colorScheme
    var reveal by remember { mutableStateOf(!vm.appearance.hideGrades) }
    if (!reveal) {
        Column(Modifier.fillMaxSize().padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center) {
            Box(Modifier.size(72.dp).background(c.secondaryContainer, CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Outlined.VisibilityOff, null, Modifier.size(32.dp), tint = c.onSecondaryContainer)
            }
            Spacer(Modifier.height(16.dp))
            Text("A jegyeid el vannak rejtve", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            Text("A szimulátor megmutatja az átlagaidat.", Modifier.padding(top = 4.dp, bottom = 20.dp),
                color = c.onSurfaceVariant, textAlign = TextAlign.Center)
            Button(onClick = { reveal = true }, shape = CircleShape) { Text("Jegyszimulátor felfedése") }
        }
        return
    }
    val subjects = remember(data) { data.gradeSummaries() }
    var selected by rememberSaveable(initialSubject, vm.activeAccount) {
        mutableStateOf(subjects.firstOrNull { it.name == initialSubject }?.name ?: subjects.firstOrNull()?.name.orEmpty())
    }
    var number by rememberSaveable { mutableIntStateOf(5) }
    var weight by rememberSaveable { mutableIntStateOf(100) }
    var customWeight by rememberSaveable { mutableStateOf(false) }
    var target by remember(selected) { mutableFloatStateOf(vm.study.goals[selected]?.toFloat() ?: 4f) }
    var picker by remember { mutableStateOf(false) }
    val simulations = vm.study.simulations
    val simulated = remember(data, simulations) { simulatedSubjects(data, simulations) }
    val group = simulated.firstOrNull { it.name == selected }
    val actual = subjects.firstOrNull { it.name == selected }?.grades?.let(::average)
    val withTrials = group?.grades?.let(::average)
    val preview = average(group?.grades.orEmpty() + Grade("preview", selected, number.toString(), number, weight, "", "", "", ""))
    val annual = annualAverageOfSubjects(simulated)
    val mine = simulations.withIndex().filter { it.value.subject == selected }

    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(16.dp, 12.dp, 16.dp, 32.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        // Hero: the subject and what the trial grades do to its average.
        item {
            Column(Modifier.fillMaxWidth().clip(MaterialTheme.shapes.extraLarge)
                .background(Brush.linearGradient(listOf(c.primaryContainer, c.tertiaryContainer.copy(alpha = .7f))))
                .padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Surface(onClick = { picker = true }, shape = CircleShape, color = c.surface.copy(alpha = .7f),
                    modifier = Modifier.semantics { contentDescription = "Tantárgy választása" }) {
                    Row(Modifier.padding(start = 12.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        SubjectDot(selected, Modifier.padding(end = 8.dp))
                        Text(selected.ifBlank { "Nincs tantárgy" }, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
                        Icon(Icons.Outlined.ExpandMore, null, Modifier.padding(start = 4.dp).size(20.dp))
                    }
                }
                Row(verticalAlignment = Alignment.Bottom) {
                    Column(Modifier.weight(1f)) {
                        Text("Most", style = MaterialTheme.typography.labelMedium, color = c.onPrimaryContainer.copy(alpha = .75f))
                        Text(avg(actual), style = MaterialTheme.typography.headlineMedium, color = c.onPrimaryContainer)
                    }
                    Icon(Icons.AutoMirrored.Outlined.ArrowForward, null, Modifier.padding(bottom = 10.dp), tint = c.onPrimaryContainer)
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                        Text("Próbajegyekkel", style = MaterialTheme.typography.labelMedium, color = c.onPrimaryContainer.copy(alpha = .75f))
                        RollingAverage(withTrials, c.onPrimaryContainer)
                    }
                }
                Delta(actual, withTrials)
            }
        }
        // Summary tiles for the whole year.
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                StatTile("Éves átlag", avg(annual), Modifier.weight(1f))
                StatTile("Ösztöndíjbecslés", annual?.let(::technikumScholarshipEstimate)?.let { "%,d Ft".format(huLocale, it) } ?: "—", Modifier.weight(1f))
            }
        }
        // Pick a grade and a weight, see the result before adding it.
        item {
            SimCard {
                CardTitle(Icons.Outlined.AddCircleOutline, "Próbajegy")
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    (1..5).forEach { n -> GradeChoice(n, n == number, Modifier.weight(1f)) { number = n } }
                }
                Text("Súly", style = MaterialTheme.typography.labelLarge, color = c.onSurfaceVariant)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    weightPresets.forEach { w ->
                        FilterChip(selected = !customWeight && weight == w, onClick = { customWeight = false; weight = w },
                            label = { Text("$w%") }, shape = CircleShape)
                    }
                    FilterChip(selected = customWeight, onClick = { customWeight = true }, label = { Text("Egyéni") }, shape = CircleShape)
                }
                AnimatedVisibility(customWeight, enter = expandVertically() + fadeIn(), exit = shrinkVertically() + fadeOut()) {
                    Column {
                        Text("${weight}%", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                        Slider(weight.toFloat(), { weight = (it / 10).toInt() * 10 }, valueRange = 10f..300f, steps = 28)
                    }
                }
                Surface(shape = MaterialTheme.shapes.medium, color = c.secondaryContainer.copy(alpha = .6f)) {
                    Row(Modifier.fillMaxWidth().padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Insights, null, Modifier.size(20.dp), tint = c.onSecondaryContainer)
                        Text("Egy $number-ös (${weight}%) után: ${avg(preview)}", Modifier.padding(start = 10.dp),
                            style = MaterialTheme.typography.bodyMedium, color = c.onSecondaryContainer)
                    }
                }
                Button(onClick = { vm.updateStudy(vm.study.copy(simulations = simulations + SimulatedGrade(selected, number, weight))) },
                    enabled = selected.isNotBlank(), shape = CircleShape, modifier = Modifier.fillMaxWidth().height(52.dp)) {
                    Icon(Icons.Outlined.Add, null, Modifier.size(20.dp))
                    Spacer(Modifier.width(8.dp))
                    Text("Próbajegy hozzáadása")
                }
            }
        }
        // Trial grades already added for this subject.
        item {
            SimCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { CardTitle(Icons.Outlined.Science, "Hozzáadott próbajegyek") }
                    if (simulations.isNotEmpty()) TextButton(onClick = { vm.updateStudy(vm.study.copy(simulations = emptyList())) }) { Text("Mind törlése") }
                }
                if (mine.isEmpty()) Text("Még nincs próbajegy ennél a tantárgynál.", color = c.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
                else FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    mine.forEach { (index, trial) ->
                        InputChip(selected = false, onClick = {
                            vm.updateStudy(vm.study.copy(simulations = simulations.filterIndexed { i, _ -> i != index }))
                        }, label = { Text("${trial.value} · ${trial.weight}%") },
                            leadingIcon = { Box(Modifier.size(10.dp).background(gradeAccent(trial.value) ?: c.primary, CircleShape)) },
                            trailingIcon = { Icon(Icons.Outlined.Close, "Próbajegy törlése", Modifier.size(16.dp)) }, shape = CircleShape)
                    }
                }
                val others = simulations.size - mine.size
                if (others > 0) Text("További $others próbajegy más tantárgyaknál.", style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
            }
        }
        // Target average and how many grades it takes.
        item {
            SimCard {
                CardTitle(Icons.Outlined.Flag, "Célátlag")
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(avg(target.toDouble()), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.width(76.dp))
                    Slider(target, { target = (it * 10).toInt() / 10f }, Modifier.weight(1f), valueRange = 1f..5f, steps = 39,
                        onValueChangeFinished = { vm.updateStudy(vm.study.copy(goals = vm.study.goals + (selected to target.toDouble()))) })
                }
                val needed = gradesNeeded(group?.grades.orEmpty(), target.toDouble(), number, weight)
                val (icon, text, tint) = when (needed) {
                    null -> Triple(Icons.Outlined.ErrorOutline, "$number-ös jegyekkel (${weight}%) ez a cél nem érhető el.", c.error)
                    0 -> Triple(Icons.Outlined.CheckCircle, "A célátlagot már eléred.", gradeAccent(5) ?: c.primary)
                    else -> Triple(Icons.Outlined.TrendingUp, "Még $needed db $number-ös kell (${weight}% súllyal).", c.primary)
                }
                Row(Modifier.animateContentSize(), verticalAlignment = Alignment.CenterVertically) {
                    Icon(icon, null, Modifier.size(20.dp), tint = tint)
                    Text(text, Modifier.padding(start = 10.dp), style = MaterialTheme.typography.bodyLarge)
                }
            }
        }
        item {
            Row(Modifier.padding(horizontal = 8.dp), verticalAlignment = Alignment.Top) {
                Icon(Icons.Outlined.Info, null, Modifier.size(16.dp).padding(top = 2.dp), tint = c.onSurfaceVariant)
                Text("A próbajegyek csak ezen a készüléken látszanak, a KRÉTA-t nem módosítják. A hivatalos ösztöndíj az előző tanév év végi átlagától függ.",
                    Modifier.padding(start = 8.dp), style = MaterialTheme.typography.bodySmall, color = c.onSurfaceVariant)
            }
        }
    }

    if (picker) ModalBottomSheet(onDismissRequest = { picker = false }) {
        Text("Tantárgy", Modifier.padding(horizontal = 24.dp, vertical = 8.dp), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        LazyColumn(contentPadding = PaddingValues(bottom = 24.dp)) {
            items(subjects) { subject ->
                val active = subject.name == selected
                Row(Modifier.fillMaxWidth().clickable(role = Role.RadioButton) { selected = subject.name; picker = false }
                    .background(if (active) c.secondaryContainer.copy(alpha = .6f) else Color.Transparent)
                    .padding(horizontal = 24.dp, vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                    SubjectDot(subject.name, Modifier.padding(end = 12.dp))
                    Text(subject.name, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
                    Text(avg(average(subject.grades)), style = MaterialTheme.typography.titleSmall, color = c.onSurfaceVariant)
                    if (active) Icon(Icons.Outlined.Check, null, Modifier.padding(start = 12.dp).size(20.dp), tint = c.primary)
                }
            }
        }
    }
}

@Composable
private fun SimCard(content: @Composable ColumnScope.() -> Unit) {
    GrafitCard(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), content = content)
    }
}

@Composable
private fun CardTitle(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(20.dp), tint = MaterialTheme.colorScheme.primary)
        Text(title, Modifier.padding(start = 8.dp), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun StatTile(label: String, value: String, modifier: Modifier) {
    GrafitCard(modifier) {
        Column(Modifier.padding(16.dp)) {
            Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(value, Modifier.padding(top = 4.dp), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold, maxLines = 1)
        }
    }
}

/** One of the five grade buttons: tinted with the grade's own colour, bouncing a little when picked. */
@Composable
private fun GradeChoice(n: Int, selected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val accent = gradeAccent(n) ?: MaterialTheme.colorScheme.primary
    val container = if (selected) accent else gradeContainer(n)
    val scale by animateFloatAsState(if (selected) 1.06f else 1f, spring(dampingRatio = .5f, stiffness = Spring.StiffnessMedium), label = "gradeChoice")
    Surface(onClick = onClick, modifier = modifier.aspectRatio(1f).graphicsLayer { scaleX = scale; scaleY = scale }
        .semantics { contentDescription = "$n-es jegy" }, shape = MaterialTheme.shapes.medium,
        color = container, contentColor = contrastColor(container), border = if (selected) null else BorderStroke(1.dp, accent.copy(alpha = .5f))) {
        Box(contentAlignment = Alignment.Center) {
            Text("$n", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun RollingAverage(value: Double?, color: Color) {
    if (value == null) { Text("—", style = MaterialTheme.typography.headlineMedium, color = color); return }
    val shown by animateFloatAsState(value.toFloat(), spring(stiffness = Spring.StiffnessLow), label = "average")
    Text(avg(shown.toDouble()), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.SemiBold, color = color)
}

@Composable
private fun Delta(before: Double?, after: Double?) {
    if (before == null || after == null) return
    val diff = roundedGradeAverage(after) - roundedGradeAverage(before)
    if (kotlin.math.abs(diff) < .005) return
    val up = diff > 0
    val color = (if (up) gradeAccent(5) else gradeAccent(1)) ?: MaterialTheme.colorScheme.primary
    Surface(shape = CircleShape, color = MaterialTheme.colorScheme.surface.copy(alpha = .8f), contentColor = color) {
        Row(Modifier.padding(horizontal = 10.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(if (up) Icons.Outlined.TrendingUp else Icons.Outlined.TrendingDown, null, Modifier.size(16.dp))
            Text((if (up) "+" else "") + "%.2f".format(huLocale, diff), Modifier.padding(start = 4.dp),
                style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
        }
    }
}
