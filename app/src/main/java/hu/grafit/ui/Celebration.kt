package hu.grafit.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import hu.grafit.data.Grade
import hu.grafit.data.today
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

/** Cards call this to throw confetti; a no-op outside the app host. */
internal val LocalCelebrate = staticCompositionLocalOf<() -> Unit> { {} }

internal object GradeCelebrations {
    /** Only fives from the last week count as news worth a celebration. */
    fun isFresh(grade: Grade, today: LocalDate): Boolean = grade.number == 5 && runCatching {
        ChronoUnit.DAYS.between(LocalDate.parse(grade.date.take(10)), today) in 0L..7L
    }.getOrDefault(false)

    /**
     * Returns the fives that are new since the last check, and the set of five ids to remember.
     * [seen] is null on the very first check: everything already there is remembered without confetti.
     */
    fun newFives(grades: List<Grade>, seen: Set<String>?, today: LocalDate): Pair<List<Grade>, Set<String>> {
        val fives = grades.filter { it.number == 5 && it.id.isNotBlank() }
        val ids = fives.mapTo(linkedSetOf()) { it.id }
        if (seen == null) return emptyList<Grade>() to ids
        return fives.filter { it.id !in seen && isFresh(it, today) } to ids
    }
}

/** Watches synced grades and celebrates a new 5 once. Hidden grades celebrate when revealed instead. */
@Composable
internal fun GradeCelebrationWatcher(grades: List<Grade>?, hidden: Boolean, celebrate: () -> Unit) {
    val context = LocalContext.current
    val hiddenNow by rememberUpdatedState(hidden)
    LaunchedEffect(grades) {
        if (grades == null) return@LaunchedEffect
        val prefs = context.getSharedPreferences("celebrations", 0)
        val (fresh, ids) = GradeCelebrations.newFives(grades, prefs.getStringSet("seen", null)?.toSet(), today())
        prefs.edit().putStringSet("seen", ids).apply()
        if (fresh.isNotEmpty() && !hiddenNow) celebrate()
    }
}

private class Piece(val angle: Float, val speed: Float, val size: Float, val spin: Float, val turn: Float,
                    val color: Color, val round: Boolean, val drift: Float)

/** A short confetti burst drawn in one canvas: no per-frame recomposition, touches pass through. */
@Composable
internal fun Confetti(burst: Int) {
    if (burst == 0) return
    val progress = remember { Animatable(0f) }
    val scheme = MaterialTheme.colorScheme
    val colors = listOf(scheme.primary, scheme.tertiary, scheme.secondary, Color(0xFF216B4A), Color(0xFFF2B705), Color(0xFFE5547A))
    val pieces = remember(burst) {
        val random = Random(burst * 7919)
        List(110) {
            Piece(angle = (-90f + (random.nextFloat() - .5f) * 150f) * PI.toFloat() / 180f,
                speed = 520f + random.nextFloat() * 900f, size = 5f + random.nextFloat() * 6f,
                spin = random.nextFloat() * 360f, turn = (random.nextFloat() - .5f) * 900f,
                color = colors[random.nextInt(colors.size)], round = random.nextInt(4) == 0, drift = (random.nextFloat() - .5f) * 60f)
        }
    }
    LaunchedEffect(burst) {
        progress.snapTo(0f)
        progress.animateTo(1f, tween(2400, easing = LinearEasing))
    }
    if (!progress.isRunning && progress.value >= 1f) return
    Canvas(Modifier.fillMaxSize().clearAndSetSemantics { }) {
        val t = progress.value * 2.4f
        val origin = Offset(size.width / 2f, size.height * .32f)
        val gravity = 1500f * density
        val fade = ((1f - progress.value) / .25f).coerceIn(0f, 1f)
        pieces.forEach { p ->
            // Air drag slows the launch so pieces float down instead of dropping like stones.
            val travel = p.speed * density * (1f - kotlin.math.exp(-2.2f * t)) / 2.2f
            val x = origin.x + cos(p.angle) * travel + sin(t * 3f + p.spin) * p.drift * density
            val y = origin.y + sin(p.angle) * travel + .5f * gravity * t * t * .35f
            if (y > size.height + 40f) return@forEach
            val s = p.size * density
            val color = p.color.copy(alpha = fade)
            if (p.round) drawCircle(color, s / 2f, Offset(x, y))
            else rotate(p.spin + p.turn * t, Offset(x, y)) {
                drawRect(color, Offset(x - s / 2f, y - s / 4f), Size(s, s / 2f))
            }
        }
    }
}
