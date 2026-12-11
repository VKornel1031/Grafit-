package hu.grafit.ui

import androidx.activity.compose.BackHandler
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import hu.grafit.data.*

@Composable
internal fun StudentModeScreen(vm: GrafitViewModel) {
    var editing by rememberSaveable { mutableStateOf(false) }
    if (editing) {
        BackHandler { editing = false }
        CustomStudentMode(vm) { editing = false }
        return
    }
    val options = vm.studentMode
    ToolPage(tag = "studentMode") {
        item { ToolHero(Icons.Outlined.School, "Tanuló mód", "Válaszd ki, hogyan látszanak a jegyeid.") }
        items(StudentMode.entries, key = { it.name }) { mode ->
            GrafitCard(Modifier.fillMaxWidth(), color = if (options.mode == mode) MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surfaceContainerLow,
                onClick = { if (mode == StudentMode.Custom) editing = true else vm.configureStudentMode(options.copy(mode = mode)) }) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    ToolIconBadge(when (mode) { StudentMode.Original -> Icons.Outlined.School; StudentMode.Fives -> Icons.Outlined.StarOutline; StudentMode.Custom -> Icons.Outlined.Tune })
                    Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                        Text(mode.title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                        Text(when (mode) {
                            StudentMode.Original -> "A KRÉTÁ-ból szinkronizált értékek"
                            StudentMode.Fives -> "Minden számszerű jegy ötös"
                            StudentMode.Custom -> "Közös alapérték és jegyenkénti beállítás"
                        }, style = MaterialTheme.typography.bodySmall)
                    }
                    RadioButton(options.mode == mode, onClick = { if (mode == StudentMode.Custom) editing = true else vm.configureStudentMode(options.copy(mode = mode)) })
                }
            }
        }
        item {
            ToolCard {
                ToolCardTitle(Icons.Outlined.Visibility, "Előnézet")
                val preview = vm.originalData?.gradeSummaries()?.firstOrNull { summary -> summary.grades.any { it.number != null && it.valueType == "Osztalyzat" } }
                    ?.grades.orEmpty().filter { it.number != null && it.valueType == "Osztalyzat" }.take(3)
                if (preview.isEmpty()) Text("A szinkronizált számszerű jegyek jelennek meg itt.")
                else Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(preview.first().subject, Modifier.weight(1f))
                    preview.forEach { grade -> SuggestionChip(onClick = {}, label = { Text(options.grade(grade).value) }, modifier = Modifier.padding(start = 4.dp)) }
                }
                if (preview.isNotEmpty()) {
                    HorizontalDivider()
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Text("Megjelenített átlag", Modifier.weight(1f))
                        Text(average(preview.map(options::grade))?.let { "%.2f".format(java.util.Locale.forLanguageTag("hu-HU"), it) } ?: "—", style = MaterialTheme.typography.headlineSmall)
                    }
                }
                Text(if (options.mode == StudentMode.Original) "Eredeti nézet" else "Helyi nézet · ${options.mode.title}", style = MaterialTheme.typography.labelMedium)
            }
        }
        item { ToolNote("Csak a helyi megjelenítés és az alkalmazásban számolt átlagok változnak. A KRÉTA adatai, a háttérértesítések és a widgetek az eredeti értékeket használják.") }
        item { OutlinedButton(onClick = { vm.configureStudentMode(options.copy(mode = StudentMode.Original)) }, modifier = Modifier.fillMaxWidth(), shape = CircleShape) { Text("Eredeti nézet visszaállítása") } }
    }
}

@Composable
private fun CustomStudentMode(vm: GrafitViewModel, onDone: () -> Unit) {
    var draft by remember(vm.activeAccount) { mutableStateOf(vm.studentMode.copy(mode = StudentMode.Custom)) }
    var search by rememberSaveable { mutableStateOf("") }
    var selected by remember { mutableStateOf<Grade?>(null) }
    val grades = vm.originalData?.grades.orEmpty().filter { it.number != null && it.valueType == "Osztalyzat" }
        .filter { search.isBlank() || it.subject.contains(search, true) || it.topic.contains(search, true) }.sortedByDescending { it.date }
    ToolPage(tag = "customStudentMode") {
        item { ToolHero(Icons.Outlined.Tune, "Egyéni tanuló mód", "Helyi nézet · az eredeti jegyek megmaradnak.") }
        item {
            ToolCard {
                Text("Alapérték minden jegyhez", style = MaterialTheme.typography.titleMedium)
                Text("Az egyedi beállítások ezt felülírják.", style = MaterialTheme.typography.bodySmall)
                GradeChoice(draft.defaultGrade) { draft = draft.copy(defaultGrade = it) }
                TextButton(onClick = { draft = draft.copy(defaultGrade = null) }) { Text("Alapérték: eredeti jegy") }
            }
        }
        item {
            PillButton("Beállítások mentése", { vm.configureStudentMode(draft); onDone() }, Modifier.fillMaxWidth(), Icons.Outlined.Check)
        }
        item { OutlinedButton(onClick = { draft = draft.copy(overrides = emptyMap()) }, modifier = Modifier.fillMaxWidth(), shape = CircleShape) { Text("Egyedi értékek törlése") } }
        item { OutlinedTextField(search, { search = it.take(100) }, label = { Text("Tantárgy vagy téma keresése") }, singleLine = true, modifier = Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.large) }
        item { ToolLabel("Jegyenkénti beállítás · ${grades.size} jegy") }
        if (grades.isEmpty()) item { ToolEmpty(Icons.Outlined.School, "Még nincs szerkeszthető, számszerű jegy.") }
        items(grades, key = { it.id }) { grade ->
            ToolListItem(grade.subject, "${grade.topic.ifBlank { grade.type }} · ${grade.date}", onClick = { selected = grade },
                supporting = { Text("Eredeti: ${grade.value}", style = MaterialTheme.typography.labelSmall) },
                trailing = { Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(draft.grade(grade).value, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                    Icon(Icons.Outlined.Edit, "Jegy szerkesztése", Modifier.padding(start = 12.dp).size(20.dp))
                } })
        }
    }
    selected?.let { grade ->
        AlertDialog(onDismissRequest = { selected = null }, title = { Text(grade.subject) }, text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("${grade.topic.ifBlank { grade.type }} · ${grade.date}\nEredeti jegy: ${grade.value}")
                GradeChoice(draft.overrides[grade.id]) { draft = draft.copy(overrides = draft.overrides + (grade.id to it)); selected = null }
                TextButton(onClick = { draft = draft.copy(overrides = draft.overrides - grade.id); selected = null }) { Text("Alapérték használata") }
            }
        }, confirmButton = { TextButton(onClick = { selected = null }) { Text("Bezárás") } })
    }
}

@Composable
private fun GradeChoice(selected: Int?, onSelect: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        (1..5).forEach { number ->
            FilterChip(selected == number, { onSelect(number) }, label = { Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { Text(number.toString()) } },
                modifier = Modifier.weight(1f), shape = CircleShape)
        }
    }
}
