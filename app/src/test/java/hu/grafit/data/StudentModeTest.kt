package hu.grafit.data

import org.junit.Assert.*
import org.junit.Test

class StudentModeTest {
    private val first = Grade("1", "Matematika", "2", 2, 200, "2026-12-01", "Dolgozat", "Tanár", "EvkoziJegyErtekeles")
    private val second = first.copy(id = "2", value = "4", number = 4, weight = 100)
    private val text = first.copy(id = "text", value = "Megfelelt", number = null, valueType = "Szoveges")
    private val data = SchoolData("Diák", "Iskola", listOf(first, second, text), emptyList(), emptyList())
    @Test fun fiveModeProjectsWithoutMutatingSourceAndRestoresExactly() {
        val projected = StudentModeOptions(StudentMode.Fives).project(data)!!
        assertEquals(listOf(5, 5, null), projected.grades.map { it.number })
        assertEquals(listOf(2, 4, null), data.grades.map { it.number })
        assertEquals(text, projected.grades.last())
        assertEquals(first.weight, projected.grades.first().weight)
        assertEquals(5.0, average(projected.grades)!!, 0.0001)
        assertSame(data, StudentModeOptions().project(data))
    }
    @Test fun individualOverridesWinOverDefaultAndNewGradesUseDefault() {
        val options = StudentModeOptions(StudentMode.Custom, 4, mapOf("1" to 5))
        assertEquals(5, options.grade(first).number)
        assertEquals(4, options.grade(second).number)
        assertEquals(4, options.grade(first.copy(id = "new")).number)
        assertEquals(text, options.grade(text))
        assertEquals(first, options.copy(defaultGrade = null, overrides = emptyMap()).grade(first))
    }
    @Test fun settingsRoundTripAndInvalidValuesCannotCreateInvalidGrades() {
        val options = StudentModeOptions(StudentMode.Custom, 3, mapOf("1" to 5))
        assertEquals(options, StudentModeOptions.parse(options.json()))
        val invalid = StudentModeOptions.parse("""{"mode":"Custom","defaultGrade":99,"overrides":{"1":0,"2":5}}""")
        assertNull(invalid.defaultGrade)
        assertEquals(first, invalid.grade(first))
        assertEquals(5, invalid.grade(second).number)
        assertEquals(StudentModeOptions(), StudentModeOptions.parse("broken"))
    }
    @Test fun modesDoNotAlterSubjectsTasksOrLessonIdentity() {
        val projected = StudentModeOptions(StudentMode.Fives).project(data)!!
        assertSame(data.lessons, projected.lessons)
        assertSame(data.tasks, projected.tasks)
        assertEquals(data.student, projected.student)
        assertEquals(data.grades.map { it.id }, projected.grades.map { it.id })
    }
}
