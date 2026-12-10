package hu.grafit.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowForward
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import hu.grafit.R

@Composable
internal fun Welcome(vm: GrafitViewModel, onLogin: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    val connecting = vm.busy || vm.profileBusy
    BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        val viewportHeight = maxHeight
        val compact = viewportHeight < 680.dp
        val spacing = if (compact) 16.dp else 24.dp
        Column(Modifier.widthIn(max = 520.dp).fillMaxWidth().verticalScroll(rememberScrollState())
            .heightIn(min = viewportHeight).padding(horizontal = 24.dp, vertical = spacing),
            verticalArrangement = Arrangement.SpaceBetween) {
            Column {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Surface(shape = RoundedCornerShape(14.dp), shadowElevation = 2.dp) {
                        Image(painterResource(R.drawable.ic_grafit), "Grafit alkalmazásikon", Modifier.size(if (compact) 40.dp else 48.dp))
                    }
                    Text("grafit", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                }
                Spacer(Modifier.height(spacing))
                WelcomeIllustration(compact)
                Spacer(Modifier.height(spacing))
                Text("Az iskolád.\nA te ritmusod.", style = if (compact) MaterialTheme.typography.headlineLarge else MaterialTheme.typography.displaySmall,
                    fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(10.dp))
                Text("Órarend, jegyek és fontos határidők. Minden egy helyen, a saját stílusodban.",
                    style = MaterialTheme.typography.bodyLarge, color = colors.onSurfaceVariant)
                Spacer(Modifier.height(28.dp))
            }
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Button(onClick = onLogin, enabled = !connecting,
                    modifier = Modifier.fillMaxWidth().heightIn(min = 60.dp), shape = CircleShape,
                    contentPadding = PaddingValues(horizontal = 22.dp, vertical = 16.dp)) {
                    Text(if (connecting) "Kapcsolódás…" else "Bejelentkezés KRÉTA-fiókkal", Modifier.weight(1f), textAlign = TextAlign.Center,
                        style = MaterialTheme.typography.titleSmall)
                    Spacer(Modifier.width(10.dp))
                    if (connecting) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                    else Icon(Icons.AutoMirrored.Outlined.ArrowForward, null, Modifier.size(20.dp))
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.Lock, null, Modifier.size(18.dp), tint = colors.onSurfaceVariant)
                    Text("A KRÉTA saját oldalán lépsz be. A jelszavadat a Grafit nem tárolja.",
                        Modifier.weight(1f), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
                }
                if (vm.savedAccounts.isNotEmpty()) {
                    Text("Mentett fiókjaid", Modifier.padding(top = 8.dp), style = MaterialTheme.typography.labelLarge, color = colors.onSurfaceVariant)
                    vm.savedAccounts.forEach { (key, name) ->
                        OutlinedButton(onClick = { vm.switchAccount(key) }, enabled = !vm.busy && !vm.profileBusy,
                            modifier = Modifier.fillMaxWidth().heightIn(min = 56.dp), shape = CircleShape,
                            contentPadding = PaddingValues(horizontal = 18.dp, vertical = 12.dp)) {
                            Icon(Icons.Outlined.PersonOutline, null, Modifier.size(20.dp))
                            Spacer(Modifier.width(12.dp))
                            Text("Belépés mentett fiókkal: $name", Modifier.weight(1f), maxLines = 2, overflow = TextOverflow.Ellipsis)
                            Spacer(Modifier.width(8.dp))
                            Icon(Icons.AutoMirrored.Outlined.ArrowForward, null, Modifier.size(18.dp))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun WelcomeIllustration(compact: Boolean) {
    val colors = MaterialTheme.colorScheme
    BoxWithConstraints(Modifier.fillMaxWidth().height(if (compact) 140.dp else 188.dp)
        .background(Brush.linearGradient(listOf(colors.primaryContainer.copy(alpha = .35f), colors.tertiaryContainer.copy(alpha = .22f))), RoundedCornerShape(32.dp))
        .clearAndSetSemantics { contentDescription = "Órarend, jegyek és határidők egy helyen" }) {
        Surface(Modifier.align(Alignment.CenterStart).padding(start = 10.dp).fillMaxWidth(.7f)
            .height(if (compact) 96.dp else 128.dp).graphicsLayer { rotationZ = -5f },
            shape = RoundedCornerShape(22.dp), color = colors.surfaceContainerHigh, shadowElevation = 6.dp) {
            Column(Modifier.padding(if (compact) 12.dp else 18.dp), verticalArrangement = Arrangement.Center) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.Outlined.CalendarMonth, null, Modifier.size(22.dp), tint = colors.primary)
                    Text("Órarend", style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                Spacer(Modifier.height(12.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    repeat(4) { index ->
                        Box(Modifier.weight(1f).height(if (compact) 18.dp else 26.dp)
                            .background(if (index == 1) colors.primary else colors.primary.copy(alpha = .13f), RoundedCornerShape(6.dp)))
                    }
                }
            }
        }
        Surface(Modifier.align(Alignment.CenterEnd).padding(end = 10.dp).offset(y = 12.dp).width(maxWidth * .45f)
            .height(if (compact) 84.dp else 112.dp).graphicsLayer { rotationZ = 7f },
            shape = RoundedCornerShape(22.dp), color = colors.secondaryContainer, contentColor = colors.onSecondaryContainer, shadowElevation = 8.dp) {
            Column(Modifier.padding(12.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Icon(Icons.Outlined.School, null, Modifier.size(if (compact) 26.dp else 34.dp))
                Spacer(Modifier.height(8.dp))
                Text("Jegyek", style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}
