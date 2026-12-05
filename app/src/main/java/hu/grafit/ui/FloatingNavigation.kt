package hu.grafit.ui

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

@Composable
internal fun FloatingNavigation(destinations: List<Pair<String, ImageVector>>, selected: Int,
                                labels: Boolean, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    Surface(modifier, shape = CircleShape, color = MaterialTheme.colorScheme.surfaceContainer,
        shadowElevation = 12.dp, tonalElevation = 2.dp,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = .4f))) {
        // One indicator pill that slides between destinations with a gentle spring.
        val density = LocalDensity.current
        val spacing = 4.dp
        var rowWidth by remember { mutableIntStateOf(0) }
        val count = destinations.size.coerceAtLeast(1)
        val itemWidth = with(density) { ((rowWidth - spacing.toPx() * (count - 1)) / count).coerceAtLeast(0f).toDp() }
        val reduced = rememberReducedMotion()
        val target = (itemWidth + spacing) * selected.coerceAtLeast(0)
        val indicator by animateDpAsState(target,
            if (reduced) snap() else spring(dampingRatio = .78f, stiffness = Spring.StiffnessMediumLow), label = "navigationIndicator")
        Box(Modifier.height(IntrinsicSize.Min).padding(6.dp)) {
            if (rowWidth > 0 && selected >= 0) Box(Modifier.offset(x = indicator).width(itemWidth).fillMaxHeight()
                .clip(CircleShape).background(MaterialTheme.colorScheme.primaryContainer))
            Row(Modifier.selectableGroup().fillMaxWidth().height(IntrinsicSize.Min).onSizeChanged { rowWidth = it.width },
                horizontalArrangement = Arrangement.spacedBy(spacing), verticalAlignment = Alignment.CenterVertically) {
                destinations.forEachIndexed { index, (title, icon) ->
                    val active = index == selected
                    val foreground by animateColorAsState(if (active) MaterialTheme.colorScheme.onPrimaryContainer
                        else MaterialTheme.colorScheme.onSurfaceVariant, label = "navigationForeground")
                    Column(Modifier.weight(1f).fillMaxHeight().heightIn(min = 48.dp).clip(CircleShape)
                        .semantics { contentDescription = title }
                        .selectable(active, role = Role.Tab, onClick = { onSelect(index) })
                        .padding(horizontal = 4.dp, vertical = 8.dp),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                        Icon(icon, null, Modifier.size(24.dp), tint = foreground)
                        if (labels || active) {
                            Spacer(Modifier.height(2.dp))
                            Text(title, color = foreground, style = MaterialTheme.typography.labelSmall,
                                maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
        }
    }
}
