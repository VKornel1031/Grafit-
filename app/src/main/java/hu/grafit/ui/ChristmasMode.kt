package hu.grafit.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AcUnit
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

/** Festive red, pine green and gold palette used while Christmas mode is on. */
internal fun christmasColors(dark: Boolean): ColorScheme = if (dark) darkColorScheme(
    primary = Color(0xFFFFB4A9), onPrimary = Color(0xFF690002),
    primaryContainer = Color(0xFF8C1D18), onPrimaryContainer = Color(0xFFFFDAD5),
    secondary = Color(0xFFA7D3B0), onSecondary = Color(0xFF0F3820),
    secondaryContainer = Color(0xFF1F5131), onSecondaryContainer = Color(0xFFC3EFCB),
    tertiary = Color(0xFFF2C04E), onTertiary = Color(0xFF3F2E00),
    tertiaryContainer = Color(0xFF5C4300), onTertiaryContainer = Color(0xFFFFDF9E),
    background = Color(0xFF1A110F), onBackground = Color(0xFFF1DFDB),
    surface = Color(0xFF1A110F), onSurface = Color(0xFFF1DFDB),
    surfaceVariant = Color(0xFF534340), onSurfaceVariant = Color(0xFFD8C2BE),
    surfaceContainerLow = Color(0xFF231917), surfaceContainer = Color(0xFF271D1B), surfaceContainerHigh = Color(0xFF322826),
    outline = Color(0xFFA08C89), outlineVariant = Color(0xFF534340))
else lightColorScheme(
    primary = Color(0xFFB3261E), onPrimary = Color.White,
    primaryContainer = Color(0xFFFFDAD5), onPrimaryContainer = Color(0xFF410001),
    secondary = Color(0xFF1E6B3A), onSecondary = Color.White,
    secondaryContainer = Color(0xFFC3EFCB), onSecondaryContainer = Color(0xFF00210C),
    tertiary = Color(0xFF7A5900), onTertiary = Color.White,
    tertiaryContainer = Color(0xFFFFDF9E), onTertiaryContainer = Color(0xFF261A00),
    background = Color(0xFFFFF8F6), onBackground = Color(0xFF231917),
    surface = Color(0xFFFFF8F6), onSurface = Color(0xFF231917),
    surfaceVariant = Color(0xFFF5DDDA), onSurfaceVariant = Color(0xFF534340),
    surfaceContainerLow = Color(0xFFFFF0EE), surfaceContainer = Color(0xFFFCEAE7), surfaceContainerHigh = Color(0xFFF6E4E1),
    outline = Color(0xFF857370), outlineVariant = Color(0xFFD8C2BE))

private class Flake(val x: Float, val y: Float, val radius: Float, val speed: Float, val sway: Float, val phase: Float, val alpha: Float)

/** Light, draw-only snowfall: one animated value, no recomposition per frame, touches pass through. */
@Composable
internal fun Snowfall(dark: Boolean, modifier: Modifier = Modifier) {
    val flakes = remember {
        val random = Random(1225)
        List(48) {
            Flake(random.nextFloat(), random.nextFloat(), 1.5f + random.nextFloat() * 2.5f, .6f + random.nextFloat() * .8f,
                6f + random.nextFloat() * 14f, random.nextFloat() * 2f * PI.toFloat(), .45f + random.nextFloat() * .45f)
        }
    }
    val time by rememberInfiniteTransition(label = "snow").animateFloat(0f, 1f,
        infiniteRepeatable(tween(24_000, easing = LinearEasing), RepeatMode.Restart), label = "snowTime")
    val color = if (dark) Color.White else Color(0xFF9FB4C7)
    Canvas(modifier.fillMaxSize().clearAndSetSemantics { }) {
        flakes.forEach { f ->
            val progress = (f.y + time * f.speed * 2f) % 1f
            val x = f.x * size.width + sin(progress * 2f * PI.toFloat() * 2f + f.phase) * f.sway * density
            drawCircle(color.copy(alpha = f.alpha), f.radius * density, Offset(x, progress * size.height))
        }
    }
}

/** Small festive banner for the home screen. */
@Composable
internal fun ChristmasBanner(today: LocalDate, modifier: Modifier = Modifier) {
    val christmas = LocalDate.of(today.year, 12, 24)
    val days = ChronoUnit.DAYS.between(today, christmas)
    val text = when {
        today.monthValue == 12 && today.dayOfMonth in 24..26 -> "Boldog karácsonyt!"
        days in 1L..60L -> "Még $days nap karácsonyig"
        else -> "Kellemes ünnepeket!"
    }
    Surface(modifier, shape = MaterialTheme.shapes.large, color = MaterialTheme.colorScheme.secondaryContainer) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.AcUnit, null, tint = MaterialTheme.colorScheme.onSecondaryContainer)
            Spacer(Modifier.width(12.dp))
            Text(text, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSecondaryContainer)
        }
    }
}
