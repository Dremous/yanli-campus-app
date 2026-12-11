package com.yanli.campus.data

import java.time.LocalDate
import java.time.format.DateTimeFormatter

object DemoData {
    private val days = listOf("周一", "周二", "周三", "周四", "周五", "周六", "周日")
        .mapIndexed { i, label -> DayInfo(i + 1, "星期${listOf("一", "二", "三", "四", "五", "六", "日")[i]}", label) }

    private fun course(
        id: String, name: String, teacher: String, room: String,
        day: Int, start: Int, end: Int, weeks: IntRange = 1..16,
    ) = Course(
        id = id, name = name, teacher = teacher, room = room, day = day,
        startSection = start, endSection = end, weeks = weeks.toList(),
        weekText = "${weeks.first}-${weeks.last}周", color = id.hashCode(),
    )

    fun schedule(): ScheduleData {
        val semesters = listOf(
            Semester("2026|3", "2026-2027 第1学期", selected = true, termNumber = 1),
            Semester("2026|12", "2026-2027 第2学期", termNumber = 2),
            Semester("2025|3", "2025-2026 第1学期", termNumber = 1),
            Semester("2025|12", "2025-2026 第2学期", termNumber = 2),
        )
        val courses = listOf(
            course("1", "高等数学A(1)", "张老师", "4号教学楼A301", 1, 1, 2),
            course("2", "大学英语", "李老师", "外语楼B203", 1, 3, 4),
            course("3", "程序设计基础", "王老师", "信息楼C405", 2, 2, 3),
            course("4", "数据结构", "刘老师", "信息楼D201", 2, 5, 6),
            course("5", "线性代数", "陈老师", "4号教学楼A205", 3, 1, 2),
            course("6", "大学体育", "赵老师", "体育馆", 3, 7, 8),
            course("7", "大学物理", "孙老师", "5号教学楼B101", 4, 1, 2),
            course("8", "操作系统", "周老师", "信息楼D302", 4, 3, 5),
            course("9", "英语视听说", "李老师", "语音室E101", 5, 5, 6),
            course("10", "形势与政策", "马老师", "综合楼201", 5, 7, 8, 1..8),
        )
        val times = listOf(
            "08:00" to "08:45", "08:55" to "09:40", "10:00" to "10:45", "10:55" to "11:40",
            "14:00" to "14:45", "14:55" to "15:40", "16:00" to "16:45", "16:55" to "17:40",
            "19:00" to "19:45", "19:55" to "20:40",
        )
        val sections = times.mapIndexed { i, (a, b) -> Section(i + 1, "第${i + 1}节", a, b) }
        return ScheduleData(
            semesters = semesters,
            currentSemester = semesters.first(),
            days = days,
            sections = sections,
            courses = courses,
            termStartDate = "2026-09-21",
            currentWeek = 12,
            profile = Profile("20260001", "演示同学", demo = true, college = "信息工程学院", major = "计算机科学与技术", className = "计科2601", gradeYear = "2026", enrollmentDate = "2026-09-01", studentStatus = "在籍"),
            demo = true,
        )
    }

    fun grades(): GradeData {
        val names = listOf(
            "高等数学A(1)" to 92.0, "大学英语" to 88.0, "程序设计基础" to 95.0,
            "线性代数" to 84.0, "大学物理" to 79.0, "数据结构" to 91.0,
            "大学体育" to 86.0, "思想道德与法治" to 90.0, "计算机导论" to 93.0,
            "军事理论" to 87.0,
        )
        val credits = listOf(5.0, 3.0, 4.0, 3.0, 4.0, 4.0, 1.0, 3.0, 2.0, 2.0)
        val records = names.mapIndexed { i, (name, score) ->
            val gp = ((score - 50) / 10).coerceIn(0.0, 5.0)
            GradeRecord(
                key = "demo-$i", academicYear = "2026-2027", semester = "1",
                courseCode = "D${100 + i}", courseName = name, courseType = "必修",
                credits = credits[i], scoreText = score.toInt().toString(), score = score,
                gradePoint = (Math.round(gp * 10) / 10.0), teacher = "演示教师",
                courseCategory = "专业课", department = "信息工程学院",
            )
        }
        return GradeData(records = records, totalCount = records.size, fetchedAt = System.currentTimeMillis())
    }

    fun calendar(): CalendarData {
        val start = LocalDate.parse("2026-08-31")
        val fmt = DateTimeFormatter.ofPattern("MM/dd")
        val holidays = listOf(
            Triple("中秋节假期", LocalDate.of(2026, 9, 25), LocalDate.of(2026, 9, 27)),
            Triple("国庆节假期", LocalDate.of(2026, 10, 1), LocalDate.of(2026, 10, 7)),
            Triple("元旦假期", LocalDate.of(2027, 1, 1), LocalDate.of(2027, 1, 1)),
        )
        val holidayDates = mutableListOf<String>()
        holidays.forEach { (_, from, to) ->
            var day = from
            while (!day.isAfter(to)) {
                holidayDates += day.format(fmt)
                day = day.plusDays(1)
            }
        }
        val rows = (1..21).map { week ->
            val monday = start.plusWeeks((week - 1).toLong())
            val sunday = monday.plusDays(6)
            val days = (0..6).map { monday.plusDays(it.toLong()).format(fmt) }
            val notes = mutableListOf<String>()
            if (week == 1) notes += "开学"
            holidays.forEach { (name, from, to) ->
                if (!to.isBefore(monday) && !from.isAfter(sunday)) notes += name
            }
            if (week == 21) notes += "寒假 2027-01-26 起"
            listOf("第${week}周") + days + listOf(notes.joinToString("；"))
        }
        return CalendarData(
            kind = "table", title = "2026-2027学年第一学期教学周历",
            columns = listOf("周次", "周一", "周二", "周三", "周四", "周五", "周六", "周日", "备注"),
            rows = rows, termStartDate = "2026-08-31", holidayDates = holidayDates,
        )
    }

    fun requirement() = PlanRequirement(totalCredits = 160.0, earnedCredits = 91.5)
}
