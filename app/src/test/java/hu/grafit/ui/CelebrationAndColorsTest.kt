package hu.grafit.ui

import hu.grafit.data.Grade
import hu.grafit.data.SchoolTask
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class CelebrationAndColorsTest {
    private val today = LocalDate.of(2026, 12, 5)
    private fun grade(id: String, number: Int?, date: String) =
        Grade(id, "Matematika", number?.toString() ?: "", number, 100, date, "", "", "")

    @Test fun firstCheckRemembersFivesWithoutCelebrating() {
        val (fresh, seen) = GradeCelebrations.newFives(listOf(grade("a", 5, "2026-12-04")), null, today)
        assertTrue(fresh.isEmpty()); assertEquals(setOf("a"), seen)
    }
    @Test fun onlyNewRecentFivesCelebrate() {
        val grades = listOf(grade("a", 5, "2026-12-04"), grade("b", 5, "2026-12-05"), grade("c", 4, "2026-12-05"), grade("d", 5, "2026-10-01"))
        val (fresh, seen) = GradeCelebrations.newFives(grades, setOf("a"), today)
        assertEquals(listOf("b"), fresh.map { it.id }); assertEquals(setOf("a", "b", "d"), seen)
    }
    @Test fun dueBadgeOnlyForHomeworkAndTestsDueTodayOrTomorrow() {
        assertEquals("Holnapra", dueLabel(SchoolTask("Fizika", "Házi feladat", "", "2026-12-06"), today))
        assertEquals("Mára", dueLabel(SchoolTask("Fizika", "Dolgozat", "", "2026-12-05"), today))
        assertNull(dueLabel(SchoolTask("Fizika", "Házi feladat", "", "2026-12-08"), today))
        assertNull(dueLabel(SchoolTask("Hír", "Faliújság", "", "2026-12-06"), today))
    }
    @Test fun subjectColoursAreStableAndOverridable() {
        val auto = subjectColorIndex("Matematika", emptyMap())
        assertEquals(auto, subjectColorIndex("  matematika ", emptyMap()))
        assertTrue(auto in SUBJECT_PALETTE_INDICES)
        assertEquals(3, subjectColorIndex("Matematika", mapOf("matematika" to 3)))
    }
    @Test fun newSettingsRoundTripAndDefaultOn() {
        val a = Appearance(subjectColors = false, subjectColorMap = mapOf("matematika" to 2), celebrations = false)
        assertEquals(a, Appearance.parse(JSONObject(a.json())))
        val old = Appearance.parse(JSONObject("""{"mode":"dark","subjectColorMap":{"fizika":99}}"""))
        assertTrue(old.subjectColors); assertTrue(old.celebrations); assertTrue(old.subjectColorMap.isEmpty())
    }
}
