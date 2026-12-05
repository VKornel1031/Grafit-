package hu.grafit.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

/** Twelve tones that stay apart from each other and from the grade colours, light-theme values. */
private val subjectPalette = listOf(
    0xFF3F6BD8, 0xFF0F8A7E, 0xFFC2477A, 0xFF8A5CD0, 0xFFD9822B, 0xFF2E8BC0,
    0xFF6E8B1F, 0xFFB3502E, 0xFF5B6BA8, 0xFF9C6B3C, 0xFF1F9D55, 0xFFB0408F
).map { Color(it) }

private val subjectPaletteNames = listOf("Kék", "Türkiz", "Rózsa", "Lila", "Narancs", "Égkék",
    "Olajzöld", "Rozsda", "Indigó", "Barna", "Zöld", "Bíbor")

internal val SUBJECT_PALETTE_INDICES = subjectPalette.indices

/** Same subject, same colour, on every device: a stable hash of the normalised name. */
internal fun subjectKey(subject: String): String = subject.trim().lowercase()

internal fun subjectColorIndex(subject: String, overrides: Map<String, Int>): Int =
    overrides[subjectKey(subject)]?.takeIf { it in SUBJECT_PALETTE_INDICES }
        ?: Math.floorMod(subjectKey(subject).fold(7) { hash, c -> hash * 31 + c.code }, subjectPalette.size)

/** The subject's colour, or null when subject colours are turned off. Lighter on dark backgrounds. */
@Composable
internal fun subjectColor(subject: String): Color? {
    val a = LocalAppearance.current
    if (!a.subjectColors || subject.isBlank()) return null
    return paletteColor(subjectColorIndex(subject, a.subjectColorMap))
}

@Composable
private fun paletteColor(index: Int): Color {
    val base = subjectPalette[index]
    return if (MaterialTheme.colorScheme.background.luminance() < .4f) lerp(base, Color.White, .35f) else base
}

/** A small round marker placed before a subject name. */
@Composable
internal fun SubjectDot(subject: String, modifier: Modifier = Modifier) {
    val color = subjectColor(subject) ?: return
    Box(modifier.size(10.dp).background(color, CircleShape))
}

@Composable
internal fun SubjectColorSettings(vm: GrafitViewModel) {
    val a = vm.appearance
    val data = vm.data
    val c = MaterialTheme.colorScheme
    val subjects = remember(data) {
        (data?.lessons.orEmpty().map { it.subject } + data?.grades.orEmpty().map { it.subject })
            .filter { it.isNotBlank() }.distinctBy { subjectKey(it) }.sortedBy { subjectKey(it) }
    }
    var open by remember { mutableStateOf<String?>(null) }
    SettingsGroup {
        SettingToggle("Tantárgyszínek", a.subjectColors, "Színes jelölés az órarendben és a jegyeknél") {
            vm.customize(a.copy(subjectColors = it))
        }
    }
    if (!a.subjectColors) return
    if (subjects.isEmpty()) { SettingsHint("Az első szinkronizálás után itt jelennek meg a tantárgyaid."); return }
    // Live preview: the first few subjects as they appear in the timetable.
    Surface(shape = MaterialTheme.shapes.extraLarge, color = c.surfaceContainerHigh) {
        Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("ÉLŐ ELŐNÉZET", style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant)
            subjects.take(3).forEachIndexed { i, subject ->
                Row(Modifier.fillMaxWidth().background(c.background, MaterialTheme.shapes.medium).padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("0${8 + i}:00", Modifier.width(48.dp), style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
                    Box(Modifier.width(3.dp).height(28.dp).background(subjectColor(subject) ?: c.primary, CircleShape))
                    Text(subject, Modifier.padding(start = 12.dp), style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium, maxLines = 1)
                }
            }
        }
    }
    SettingsLabel("Tantárgyak")
    SettingsGroup {
        subjects.forEachIndexed { i, subject ->
            val selected = subjectColorIndex(subject, a.subjectColorMap)
            val custom = subjectKey(subject) in a.subjectColorMap
            val expanded = open == subject
            Row(Modifier.fillMaxWidth().clickable { open = if (expanded) null else subject }.padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(28.dp).background(paletteColor(selected), CircleShape))
                Column(Modifier.weight(1f).padding(start = 14.dp)) {
                    Text(subject, style = MaterialTheme.typography.bodyLarge, maxLines = 1)
                    Text("${subjectPaletteNames[selected]} · ${if (custom) "saját" else "automatikus"}", style = MaterialTheme.typography.bodySmall,
                        color = c.onSurfaceVariant)
                }
                Icon(if (expanded) Icons.Outlined.ExpandLess else Icons.Outlined.ExpandMore, if (expanded) "Bezárás" else "Szín választása", tint = c.onSurfaceVariant)
            }
            AnimatedVisibility(expanded) {
                Row(Modifier.horizontalScroll(rememberScrollState()).padding(start = 58.dp, end = 16.dp, bottom = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    SUBJECT_PALETTE_INDICES.forEach { index ->
                        val color = paletteColor(index)
                        val chosen = index == selected
                        Box(Modifier.size(36.dp).background(color, CircleShape)
                            .then(if (chosen) Modifier.border(3.dp, c.onSurface, CircleShape) else Modifier)
                            .clickable { vm.customize(a.copy(subjectColorMap = a.subjectColorMap + (subjectKey(subject) to index))) }
                            .semantics { contentDescription = "$subject: ${subjectPaletteNames[index]}" },
                            contentAlignment = Alignment.Center) {
                            if (chosen) Icon(Icons.Outlined.Check, null, Modifier.size(18.dp), tint = contrastColor(color))
                        }
                    }
                }
            }
            if (i < subjects.lastIndex) HorizontalDivider(Modifier.padding(start = 58.dp), color = c.outlineVariant.copy(alpha = .5f))
        }
    }
    if (a.subjectColorMap.isNotEmpty()) FilledTonalButton(onClick = { vm.customize(a.copy(subjectColorMap = emptyMap())) },
        shape = CircleShape, modifier = Modifier.fillMaxWidth()) {
        Icon(Icons.Outlined.Refresh, null, Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Text("Automatikus színek visszaállítása")
    }
}
