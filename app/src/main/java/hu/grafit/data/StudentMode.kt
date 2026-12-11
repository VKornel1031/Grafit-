package hu.grafit.data

import org.json.JSONObject

enum class StudentMode(val title: String) {
    Original("Eredeti jegyek"), Fives("Ötös tanuló mód"), Custom("Egyéni tanuló mód")
}

/** A reversible view projection. Raw school data and notification rules never use these values. */
data class StudentModeOptions(val mode: StudentMode = StudentMode.Original, val defaultGrade: Int? = null,
                              val overrides: Map<String, Int> = emptyMap()) {
    fun grade(original: Grade): Grade {
        if (original.number == null || original.valueType != "Osztalyzat") return original
        val number = when (mode) {
            StudentMode.Original -> null
            StudentMode.Fives -> 5
            StudentMode.Custom -> overrides[original.id] ?: defaultGrade
        }?.takeIf { it in 1..5 } ?: return original
        return original.copy(number = number, value = number.toString())
    }
    fun project(data: SchoolData?): SchoolData? = if (mode == StudentMode.Original) data else data?.copy(grades = data.grades.map(::grade))
    fun json(): String = JSONObject().put("mode", mode.name).put("defaultGrade", defaultGrade)
        .put("overrides", JSONObject(overrides.filterValues { it in 1..5 })).toString()
    companion object {
        fun parse(value: String?): StudentModeOptions = runCatching {
            val j = JSONObject(value ?: "{}")
            val overrides = j.optJSONObject("overrides") ?: JSONObject()
            StudentModeOptions(StudentMode.entries.find { it.name == j.text("mode") } ?: StudentMode.Original,
                j.optInt("defaultGrade").takeIf { it in 1..5 }, overrides.keys().asSequence().mapNotNull { key ->
                    overrides.optInt(key).takeIf { key.isNotBlank() && it in 1..5 }?.let { key to it }
                }.toMap())
        }.getOrDefault(StudentModeOptions())
    }
}
