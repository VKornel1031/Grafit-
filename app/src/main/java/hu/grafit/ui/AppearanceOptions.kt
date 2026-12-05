package hu.grafit.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.Code
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp

@Composable
internal fun AppearanceOptions(vm: GrafitViewModel) {
    val a = vm.appearance
    var cssEditor by rememberSaveable { mutableStateOf(false) }
    var colorEditor by rememberSaveable { mutableStateOf<String?>(null) }
    var allColors by rememberSaveable { mutableStateOf(false) }
    var resetColors by rememberSaveable { mutableStateOf(false) }
    var reset by rememberSaveable { mutableStateOf(false) }
    val tokens = ThemeCss.parse(a.customCss)
    val c = MaterialTheme.colorScheme
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SettingsHint("A saját színek felülírják a Material You és a paletta színeit.")
        SettingsLabel("Színszerepek")
        SettingsGroup {
            val basic = listOf("primary" to "Elsődleges szín", "secondary" to "Másodlagos szín", "tertiary" to "Harmadlagos szín",
                "background" to "Háttér", "surface" to "Felületek", "card" to "Kártyák háttere")
            val shown = basic + if (allColors) ThemeCss.colors.filter { name -> basic.none { it.first == name } && !name.startsWith("grade-") }.map { it to "CSS · $it" } else emptyList()
            shown.forEachIndexed { i, (name, label) ->
                ColorRoleRow(label, tokens[name]?.let(::cssColor) ?: roleDefault(name), tokens[name] ?: "Alap") { colorEditor = name }
                if (i < shown.lastIndex) HorizontalDivider(Modifier.padding(start = 62.dp), color = c.outlineVariant.copy(alpha = .5f))
            }
            TextButton(onClick = { allColors = !allColors }, modifier = Modifier.padding(start = 8.dp)) {
                Text(if (allColors) "Kevesebb színszerep" else "Összes színszerep")
            }
        }
        SettingsLabel("Jegyszínek")
        SettingsGroup {
            Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 14.dp), horizontalArrangement = Arrangement.SpaceEvenly) {
                (1..5).forEach { n ->
                    val name = "grade-$n"
                    val color = tokens[name]?.let(::cssColor) ?: roleDefault(name)
                    Column(Modifier.clip(MaterialTheme.shapes.medium).clickable { colorEditor = name }.padding(6.dp),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(Modifier.size(44.dp).background(color, CircleShape), contentAlignment = Alignment.Center) {
                            Text("$n", color = contrastColor(color), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                        }
                        Text(if (tokens[name] != null) "Saját" else "Alap", style = MaterialTheme.typography.labelSmall, color = c.onSurfaceVariant)
                    }
                }
            }
        }
        SettingsLabel("CSS-téma")
        SettingsGroup {
            SettingsLink("Egyéni CSS-téma szerkesztése", "--grafit- változók egy :root blokkban", Icons.Outlined.Code) { cssEditor = true }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledTonalButton(onClick = { resetColors = true }, enabled = tokens.keys.any { it in ThemeCss.colors }, shape = CircleShape, modifier = Modifier.weight(1f)) {
                Text("Színek visszaállítása", maxLines = 1)
            }
            OutlinedButton(onClick = { reset = true }, shape = CircleShape, modifier = Modifier.weight(1f),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = c.error)) {
                Text("Minden alaphelyzetbe", maxLines = 1)
            }
        }
    }
    colorEditor?.let { role ->
        val fallback = roleDefault(role)
        var value by rememberSaveable(role) { mutableStateOf(ThemeCss.parse(a.customCss)[role] ?: "#%06X".format(fallback.toArgb() and 0xFFFFFF)) }
        val validation = runCatching { ThemeCss.replace(a.customCss, role, value) }
        SettingsDialog(Icons.Outlined.Palette, "Szín · $role", { colorEditor = null }, "Alkalmazás", {
            vm.customize(a.copy(customCss = validation.getOrThrow())); colorEditor = null
        }, confirmEnabled = validation.isSuccess) {
            ColorWheel(value) { value = it }
            OutlinedTextField(value, { value = it }, singleLine = true, label = { Text("Hex szín") }, shape = MaterialTheme.shapes.medium,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Ascii), isError = validation.isFailure, modifier = Modifier.fillMaxWidth())
            if (validation.isSuccess) Box(Modifier.fillMaxWidth().height(56.dp).background(cssColor(value), MaterialTheme.shapes.medium))
            else Text(validation.exceptionOrNull()?.message.orEmpty(), color = MaterialTheme.colorScheme.error)
            TextButton(onClick = { vm.customize(a.copy(customCss = ThemeCss.replace(a.customCss, role, null))); colorEditor = null }) { Text("Eredeti szín visszaállítása") }
        }
    }
    if (cssEditor) {
        var draft by rememberSaveable { mutableStateOf(a.customCss) }
        val validation = runCatching { ThemeCss.parse(draft) }
        SettingsDialog(Icons.Outlined.Code, "Egyéni CSS-téma", { cssEditor = false }, "Alkalmazás", {
            vm.customize(a.copy(customCss = draft)); cssEditor = false
        }, confirmEnabled = validation.isSuccess) {
            OutlinedTextField(draft, { draft = it }, modifier = Modifier.fillMaxWidth(), minLines = 6, shape = MaterialTheme.shapes.medium,
                textStyle = MaterialTheme.typography.bodySmall.copy(fontFamily = FontFamily.Monospace),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Ascii), isError = validation.isFailure)
            validation.exceptionOrNull()?.message?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            TextButton(onClick = { draft = ThemeCss.template }) { Text("Példa betöltése") }
            Text("Színek: ${ThemeCss.colors.joinToString()}. Egyéb: radius, font-scale, font-family (sans/serif/mono), toolbar és navigation (pill/standard), card-style (filled/outlined/elevated). Minden név előtt --grafit- áll.", style = MaterialTheme.typography.bodySmall)
        }
    }
    if (resetColors) AlertDialog(onDismissRequest = { resetColors = false }, title = { Text("Saját színek visszaállítása?") },
        text = { Text("Az összes saját felületi és jegyszín törlődik a CSS-témából. A kiválasztott paletta vagy Material You színei térnek vissza. Az elrendezés, betűk és egyéb beállítások megmaradnak.") },
        confirmButton = { TextButton(onClick = {
            vm.customize(a.copy(customCss = ThemeCss.resetColors(a.customCss)))
            resetColors = false
        }) { Text("Színek visszaállítása") } },
        dismissButton = { TextButton(onClick = { resetColors = false }) { Text("Mégse") } })
    if (reset) AlertDialog(onDismissRequest = { reset = false }, title = { Text("Megjelenés visszaállítása?") },
        text = { Text("A téma, CSS és elrendezés alapértékekre áll. A profilod és az iskolai adatok megmaradnak.") },
        confirmButton = { TextButton(onClick = { vm.customize(Appearance()); reset = false }) { Text("Visszaállítás") } },
        dismissButton = { TextButton(onClick = { reset = false }) { Text("Mégse") } })
}

@Composable
private fun ColorRoleRow(label: String, color: Color, value: String, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(32.dp).background(color, CircleShape).border(1.dp, MaterialTheme.colorScheme.outlineVariant, CircleShape))
        Text(label, Modifier.weight(1f).padding(start = 14.dp), style = MaterialTheme.typography.bodyLarge)
        Text(value, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Icon(Icons.Outlined.ChevronRight, null, Modifier.padding(start = 4.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun roleDefault(role: String): Color {
    val c = MaterialTheme.colorScheme
    return when (role) {
        "primary" -> c.primary; "secondary" -> c.secondary; "tertiary" -> c.tertiary
        "background" -> c.background; "surface" -> c.surface; "card" -> c.surfaceContainerLow
        "on-primary" -> c.onPrimary; "primary-container" -> c.primaryContainer; "on-primary-container" -> c.onPrimaryContainer
        "on-secondary" -> c.onSecondary; "secondary-container" -> c.secondaryContainer; "on-secondary-container" -> c.onSecondaryContainer
        "on-tertiary" -> c.onTertiary; "tertiary-container" -> c.tertiaryContainer; "on-tertiary-container" -> c.onTertiaryContainer
        "on-background" -> c.onBackground; "on-surface" -> c.onSurface; "surface-variant" -> c.surfaceVariant
        "on-surface-variant" -> c.onSurfaceVariant; "outline" -> c.outline; "outline-variant" -> c.outlineVariant
        "error" -> c.error; "on-error" -> c.onError; "error-container" -> c.errorContainer; "on-error-container" -> c.onErrorContainer
        else -> if (role.startsWith("grade-")) listOf("#BA1A1A", "#B65B16", "#927000", "#4D7C4A", "#216B4A")[role.last().digitToInt() - 1].let(::cssColor) else c.onSurface
    }
}
