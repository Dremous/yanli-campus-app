package com.yanli.campus.data

import kotlinx.serialization.Serializable

@Serializable
data class Profile(
    val xh: String = "",
    val xm: String = "",
    val demo: Boolean = false,
    val gender: String = "",
    val college: String = "",
    val major: String = "",
    val className: String = "",
    val gradeYear: String = "",
    val enrollmentDate: String = "",
    val studentStatus: String = "",
) {
    val displayName: String get() = xm.ifEmpty { xh }
    val hasAcademicInfo: Boolean
        get() = listOf(gender, college, major, className, gradeYear, enrollmentDate, studentStatus)
            .any { it.isNotBlank() }
}

@Serializable
data class Semester(
    val value: String,
    val label: String,
    val selected: Boolean = false,
    val termNumber: Int = 0,
) {
    val isThirdTerm: Boolean get() = termNumber == 3
    val academicYearStart: Int
        get() = value.split("|").firstOrNull()?.toIntOrNull()
            ?: Regex("(\\d{4})").find(value)?.groupValues?.get(1)?.toIntOrNull() ?: 0

    val chronologicalIndex: Int get() = academicYearStart * 2 + if (termNumber == 2) 1 else 0
}

/**
 * 学期名称用于导航栏 / 选择栏展示，去掉冗余的“学年”字样并限制长度，避免超出屏幕。
 */
fun semesterText(label: String, maxLength: Int = 12): String {
    val clean = label.replace("学年", "").replace(" ", "").trim()
    if (clean.isEmpty()) return "选择学期"
    return if (clean.length <= maxLength) clean else clean.take(maxLength - 1) + "…"
}

fun currentAcademicSemester(today: java.time.LocalDate = java.time.LocalDate.now()): Semester {
    val year = if (today.monthValue >= 8) today.year else today.year - 1
    val term = if (today.monthValue in 2..7) 2 else 1
    return Semester(
        value = "$year|${if (term == 1) "3" else "12"}",
        label = "$year-${year + 1} 第${term}学期",
        termNumber = term,
    )
}

@Serializable
data class Section(val index: Int, val label: String, val start: String = "", val end: String = "") {
    val timeText: String get() = if (start.isEmpty()) "" else "$start-$end"
}

@Serializable
data class DayInfo(val index: Int, val label: String, val short: String)

@Serializable
data class Course(
    val id: String,
    val name: String,
    val teacher: String = "",
    val room: String = "",
    val day: Int,
    val startSection: Int,
    val endSection: Int,
    val weeks: List<Int> = emptyList(),
    val weekText: String = "",
    val color: Int = 0,
) {
    val span: Int get() = endSection - startSection + 1
    fun visibleInWeek(week: Int): Boolean = weeks.isEmpty() || weeks.contains(week)
}

@Serializable
data class ScheduleData(
    val semesters: List<Semester> = emptyList(),
    val currentSemester: Semester? = null,
    val days: List<DayInfo> = emptyList(),
    val sections: List<Section> = emptyList(),
    val courses: List<Course> = emptyList(),
    val termStartDate: String = "",
    val currentWeek: Int = 0,
    val profile: Profile? = null,
    val warning: String = "",
    val demo: Boolean = false,
    val fetchedAt: Long = 0L,
)

@Serializable
data class GradeRecord(
    val key: String,
    val academicYear: String = "",
    val semester: String = "",
    val courseCode: String = "",
    val courseName: String = "",
    val courseType: String = "",
    val credits: Double = 0.0,
    val scoreText: String = "—",
    val score: Double? = null,
    val gradePoint: Double? = null,
    val remark: String = "",
    val examType: String = "正常",
    val courseAttribute: String = "",
    val courseCategory: String = "",
    val teacher: String = "",
    val department: String = "",
    val degreeCourse: Boolean = false,
    val invalid: Boolean = false,
) {
    val passed: Boolean get() = !invalid && (score ?: 0.0) >= 60.0
    val termLabel: String get() = listOf(academicYear, semester).filter { it.isNotBlank() }.joinToString(" ")
}

@Serializable
data class GradeData(
    val records: List<GradeRecord> = emptyList(),
    val totalCount: Int = 0,
    val warning: String = "",
    val fetchedAt: Long = 0L,
)

@Serializable
data class CalendarData(
    val kind: String = "table",
    val title: String = "校历",
    val columns: List<String> = emptyList(),
    val rows: List<List<String>> = emptyList(),
    val imageUrl: String = "",
    val remoteUrl: String = "",
    val termStartDate: String = "",
    val warning: String = "",
    val officialUrl: String = "",
    val holidayDates: List<String> = emptyList(),
)

@Serializable
data class PlanRequirement(val totalCredits: Double, val earnedCredits: Double = 0.0, val fetchedAt: Long = 0L) {
    val valid: Boolean get() = totalCredits in 60.0..400.0
}

@Serializable
data class ElectricityProject(val id: String, val name: String)

@Serializable
data class ElectricityRoom(
    val id: String,
    val roomNo: String,
    val projectId: String,
    val projectName: String,
    val topName: String,
    val account: String,
    val remark: String,
) {
    val locationName: String get() = roomNo
}

@Serializable
data class ElectricityBinding(
    val token: String,
    val projectId: String,
    val projectName: String,
    val roomId: String,
    val roomNo: String,
    val topName: String,
) {
    val locationName: String get() = roomNo
}

@Serializable
data class ElectricityMeter(
    val meterId: String,
    val roomId: String = "",
    val roomNo: String = "",
    val meterType: String = "",
    val meterSn: String = "",
    val balance: Double = 0.0,
    val dayUse: Double = 0.0,
    val unit: String = "kW·h",
    val circuits: List<String> = emptyList(),
    val feeType: Int = 0,
    val offline: Boolean = false,
    val openOrClose: Boolean = true,
) {
    val isWater: Boolean get() = meterType == "2"
    val isAirConditioner: Boolean get() = circuits.any { it.contains("空调") } || circuits.isEmpty()
    val title: String
        get() = when {
            isWater -> "宿舍水费"
            circuits.any { it.contains("空调") } -> "空调电费"
            circuits.filter { it.isNotBlank() }.isNotEmpty() -> circuits.filter { it.isNotBlank() }.joinToString(" / ")
            else -> "宿舍电费"
        }
    val circuitSummary: String
        get() = circuits.filter { it.isNotBlank() }.joinToString(" · ").ifBlank { if (isWater) "水表" else "电表" }
    val statusLabel: String
        get() = when {
            offline -> "离线"
            feeType == 1 -> "余额不足"
            feeType != 0 -> "欠费"
            !openOrClose -> "已关闭"
            else -> "正常"
        }
    val normal: Boolean get() = !offline && feeType == 0 && openOrClose
}
