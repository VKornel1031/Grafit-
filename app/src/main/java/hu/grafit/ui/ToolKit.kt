package hu.grafit.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ChevronLeft
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

// One visual language for every tool: gradient hero, outlined cards, pill buttons, quiet notes.

/** Standard scrolling page for a tool. */
@Composable
internal fun ToolPage(modifier: Modifier = Modifier, tag: String? = null, content: LazyListScope.() -> Unit) {
    LazyColumn(modifier.fillMaxSize().then(if (tag != null) Modifier.testTag(tag) else Modifier),
        contentPadding = PaddingValues(start = 16.dp, top = 12.dp, end = 16.dp, bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp), content = content)
}

/** Gradient header card: an icon, a headline, a line of context and optional extra content. */
@Composable
internal fun ToolHero(icon: ImageVector, title: String, subtitle: String? = null, content: @Composable ColumnScope.() -> Unit = {}) {
    val c = MaterialTheme.colorScheme
    Column(Modifier.fillMaxWidth().clip(MaterialTheme.shapes.extraLarge)
        .background(Brush.linearGradient(listOf(c.primaryContainer, c.tertiaryContainer.copy(alpha = .7f))))
        .padding(20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(Modifier.size(44.dp).background(c.surface.copy(alpha = .7f), CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, null, Modifier.size(24.dp), tint = c.primary)
        }
        Text(title, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold, color = c.onPrimaryContainer)
        if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = c.onPrimaryContainer.copy(alpha = .8f))
        content()
    }
}

/** Outlined app card with standard padding. */
@Composable
internal fun ToolCard(modifier: Modifier = Modifier, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    GrafitCard(modifier.fillMaxWidth(), onClick = onClick) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}

/** Card heading with a primary-tinted icon and an optional action on the right. */
@Composable
internal fun ToolCardTitle(icon: ImageVector, title: String, action: (@Composable () -> Unit)? = null) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(20.dp), tint = MaterialTheme.colorScheme.primary)
        Text(title, Modifier.weight(1f).padding(start = 8.dp), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        action?.invoke()
    }
}

/** Small coloured section label between cards. */
@Composable
internal fun ToolLabel(text: String) {
    Text(text, Modifier.padding(start = 4.dp, top = 6.dp), style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.SemiBold)
}

/** Friendly empty state: a tonal icon and one line of text. */
@Composable
internal fun ToolEmpty(icon: ImageVector, text: String) {
    Column(Modifier.fillMaxWidth().padding(vertical = 28.dp, horizontal = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.size(56.dp).background(MaterialTheme.colorScheme.secondaryContainer, CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, null, Modifier.size(26.dp), tint = MaterialTheme.colorScheme.onSecondaryContainer)
        }
        Text(text, Modifier.padding(top = 12.dp), textAlign = TextAlign.Center, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/** Quiet footnote with an info icon. */
@Composable
internal fun ToolNote(text: String) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.Top) {
        Icon(Icons.Outlined.Info, null, Modifier.padding(top = 2.dp).size(16.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(text, Modifier.padding(start = 8.dp), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/** Round tonal icon used at the start of list rows. */
@Composable
internal fun ToolIconBadge(icon: ImageVector, container: Color = MaterialTheme.colorScheme.secondaryContainer,
                           content: Color = MaterialTheme.colorScheme.onSecondaryContainer) {
    Box(Modifier.size(40.dp).background(container, CircleShape), contentAlignment = Alignment.Center) {
        Icon(icon, null, Modifier.size(20.dp), tint = content)
    }
}

/** A tappable card row: leading badge, title, subtitle, optional extra and trailing content. */
@Composable
internal fun ToolListItem(title: String, subtitle: String? = null, icon: ImageVector? = null, onClick: (() -> Unit)? = null,
                          leading: (@Composable () -> Unit)? = null, trailing: (@Composable () -> Unit)? = null,
                          supporting: (@Composable ColumnScope.() -> Unit)? = null) {
    GrafitCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            when {
                leading != null -> leading()
                icon != null -> ToolIconBadge(icon)
            }
            Column(Modifier.weight(1f).padding(start = if (leading != null || icon != null) 14.dp else 2.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2, overflow = TextOverflow.Ellipsis)
                supporting?.invoke(this)
            }
            if (trailing != null) trailing()
            else if (onClick != null) Icon(Icons.Outlined.ChevronRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

/** Full-width pill button; tonal for secondary actions. */
@Composable
internal fun PillButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, icon: ImageVector? = null,
                        enabled: Boolean = true, tonal: Boolean = false) {
    val content: @Composable RowScope.() -> Unit = {
        if (icon != null) { Icon(icon, null, Modifier.size(18.dp)); Spacer(Modifier.width(8.dp)) }
        Text(text, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    if (tonal) FilledTonalButton(onClick, modifier.heightIn(min = 48.dp), enabled = enabled, shape = CircleShape, content = content)
    else Button(onClick, modifier.heightIn(min = 48.dp), enabled = enabled, shape = CircleShape, content = content)
}

/** Pill with previous / label / next, for weeks, months and two-week ranges. */
@Composable
internal fun PeriodSwitcher(label: String, onPrevious: () -> Unit, onNext: () -> Unit, onToday: (() -> Unit)? = null,
                            previousEnabled: Boolean = true, nextEnabled: Boolean = true,
                            previousLabel: String = "Előző", nextLabel: String = "Következő") {
    Surface(shape = CircleShape, color = MaterialTheme.colorScheme.surfaceContainer, modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(4.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onPrevious, enabled = previousEnabled) { Icon(Icons.Outlined.ChevronLeft, previousLabel) }
            TextButton(onClick = { onToday?.invoke() }, enabled = onToday != null, modifier = Modifier.weight(1f)) {
                Text(label, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurface, textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            IconButton(onClick = onNext, enabled = nextEnabled) { Icon(Icons.Outlined.ChevronRight, nextLabel) }
        }
    }
}

/** Small rounded status chip. */
@Composable
internal fun StatusChip(text: String, container: Color = MaterialTheme.colorScheme.secondaryContainer,
                        content: Color = MaterialTheme.colorScheme.onSecondaryContainer) {
    Surface(shape = CircleShape, color = container, contentColor = content) {
        Text(text, Modifier.padding(horizontal = 10.dp, vertical = 3.dp), style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
    }
}

/** Compact number tile. */
@Composable
internal fun ToolStat(label: String, value: String, modifier: Modifier = Modifier) {
    GrafitCard(modifier) {
        Column(Modifier.padding(14.dp)) {
            Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
            Text(value, Modifier.padding(top = 4.dp), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold, maxLines = 1)
        }
    }
}
