package com.yanli.campus.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.semesterText
import com.yanli.campus.data.Course
import com.yanli.campus.data.ScheduleData

private val sectionTimes = listOf(
    "08:00" to "08:45", "08:55" to "09:40", "10:00" to "10:45", "10:55" to "11:40",
    "14:00" to "14:45", "14:55" to "15:40", "16:00" to "16:45", "16:55" to "17:40",
    "19:00" to "19:45", "19:55" to "20:40", "20:50" to "21:35", "21:45" to "22:30",
)

@Composable
fun ScheduleScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val data = vm.schedule
    var selectedWeek by remember(data?.currentWeek, data?.currentSemester?.value) {
        mutableStateOf(if ((data?.currentWeek ?: 0) > 0) data!!.currentWeek else 1)
    }
    var menuOpen by remember { mutableStateOf(false) }
    val maxWeek = maxOf(20, data?.courses?.flatMap { it.weeks }?.maxOrNull() ?: 20)
    val weekListState = rememberLazyListState()
    LaunchedEffect(selectedWeek, maxWeek) {
        weekListState.animateScrollToItem((selectedWeek - 1).coerceIn(0, maxWeek - 1))
    }

    PageContainer(modifier = modifier, wide = wide, maxWidth = 1100.dp) {
        PageHeader(
            title = "课表",
            subtitle = listOfNotNull(data?.profile?.displayName?.takeIf { it.isNotBlank() }, data?.currentSemester?.label)
                .joinToString(" · ").ifBlank { "烟台理工学院教务课表" },
            demo = vm.isDemo,
            loading = vm.loadingSchedule,
            onRefresh = if (vm.isDemo) null else ({ vm.refreshSchedule(data?.currentSemester?.value) }),
        )

        CampusCard(padding = 14) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Badge("第${selectedWeek}周", MaterialTheme.colorScheme.primary, solid = true)
                Spacer(Modifier.width(8.dp))
                if (vm.isDemo) {
                    Badge("示例", MaterialTheme.colorScheme.tertiary)
                    Spacer(Modifier.width(8.dp))
                }
                Spacer(Modifier.weight(1f))
                Box(Modifier.widthIn(max = 168.dp)) {
                    FilterChip(
                        selected = true,
                        onClick = { menuOpen = true },
                        label = {
                            Text(
                                semesterText(data?.currentSemester?.label.orEmpty(), 10),
                                style = MaterialTheme.typography.labelLarge,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        },
                        trailingIcon = { Icon(Icons.Outlined.ExpandMore, null, modifier = Modifier.size(18.dp)) },
                        shape = MaterialTheme.shapes.small,
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = MaterialTheme.colorScheme.secondaryContainer,
                            selectedLabelColor = MaterialTheme.colorScheme.onSecondaryContainer,
                            selectedLeadingIconColor = MaterialTheme.colorScheme.onSecondaryContainer,
                            selectedTrailingIconColor = MaterialTheme.colorScheme.onSecondaryContainer,
                        ),
                    )
                    DropdownMenu(
                        expanded = menuOpen,
                        onDismissRequest = { menuOpen = false },
                        modifier = Modifier.heightIn(max = 320.dp),
                    ) {
                        data?.semesters.orEmpty().forEach { sem ->
                            DropdownMenuItem(
                                text = { Text(sem.label, fontSize = 13.sp) },
                                onClick = {
                                    menuOpen = false
                                    selectedWeek = 1
                                    vm.refreshSchedule(sem.value)
                                },
                            )
                        }
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            LazyRow(
                state = weekListState,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                items(maxWeek) { index ->
                    val week = index + 1
                    val selected = week == selectedWeek
                    val isCurrent = week == data?.currentWeek
                    FilterChip(
                        selected = selected,
                        onClick = { selectedWeek = week },
                        label = {
                            Text(
                                "$week",
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
                            )
                        },
                        leadingIcon = if (isCurrent) {
                            { Box(Modifier.size(5.dp).clip(CircleShape).background(MaterialTheme.colorScheme.primary)) }
                        } else null,
                        shape = CircleShape,
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = MaterialTheme.colorScheme.primary,
                            selectedLabelColor = MaterialTheme.colorScheme.onPrimary,
                            selectedLeadingIconColor = MaterialTheme.colorScheme.onPrimary,
                        ),
                    )
                }
            }
        }

        Spacer(Modifier.height(14.dp))

        CampusCard(padding = 0) {
            when {
                vm.loadingSchedule && data == null -> LoadingBlock("正在读取课表…")
                vm.scheduleError.isNotBlank() && data == null -> ErrorBlock(vm.scheduleError) {
                    vm.refreshSchedule(data?.currentSemester?.value)
                }
                data == null -> EmptyBlock("暂无课表数据，请下拉刷新")
                data.courses.isEmpty() -> EmptyBlock(data.warning.ifBlank { "本学期没有排课记录" })
                else -> CourseGrid(data, selectedWeek, wide)
            }
        }
        if (vm.scheduleError.isNotBlank() && data != null) {
            Spacer(Modifier.height(10.dp))
            Text(vm.scheduleError, fontSize = 11.sp, color = MaterialTheme.colorScheme.error)
        }
    }
}

@Composable
private fun CourseGrid(data: ScheduleData, week: Int, wide: Boolean) {
    if (wide) {
        CourseGridBody(data, week, wide, Modifier.fillMaxWidth())
    } else {
        Box(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
            CourseGridBody(data, week, wide, Modifier.width(680.dp))
        }
    }
}

@Composable
private fun CourseGridBody(data: ScheduleData, week: Int, wide: Boolean, modifier: Modifier) {
    val courses = data.courses.filter { it.visibleInWeek(week) }
    val sections = if (data.sections.isEmpty()) (1..8).map { com.yanli.campus.data.Section(it, "第${it}节") } else data.sections
    val days = if (data.days.size == 7) data.days else listOf("一", "二", "三", "四", "五", "六", "日")
        .mapIndexed { i, d -> com.yanli.campus.data.DayInfo(i + 1, "星期$d", "周$d") }

    BoxWithConstraints(modifier) {
        val totalWidth = maxWidth
        val timeWidth = 48.dp
        val dayWidth = (totalWidth - timeWidth) / 7
        val cellHeight = if (wide) 76.dp else 66.dp
        val headerHeight = 38.dp
        val outline = MaterialTheme.colorScheme.outline
        val rowCount = sections.size

        Column {
            Row(
                Modifier.fillMaxWidth().height(headerHeight)
                    .background(MaterialTheme.colorScheme.surfaceContainerHigh),
            ) {
                Spacer(Modifier.width(timeWidth))
                days.forEach { day ->
                    Box(Modifier.width(dayWidth).fillMaxHeight(), contentAlignment = Alignment.Center) {
                        Text(
                            day.short,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Medium,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }
                }
            }
            Row(Modifier.fillMaxWidth().height(cellHeight * rowCount)) {
                Column(Modifier.width(timeWidth).fillMaxHeight()) {
                    sections.forEach { section ->
                        Column(
                            Modifier.fillMaxWidth().height(cellHeight),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                        ) {
                            Text("第${section.index}节", fontSize = 9.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            val times = sectionTimes.getOrNull(section.index - 1)
                            if (times != null) {
                                Text(times.first, fontSize = 7.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.65f))
                                Text(times.second, fontSize = 7.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.65f))
                            }
                        }
                    }
                }
                Box(
                    Modifier.weight(1f).fillMaxHeight().background(outline.copy(alpha = 0.035f)),
                ) {
                    GridLines(rowCount, cellHeight, outline)
                    courses.forEach { course ->
                        val index = course.day.coerceIn(1, 7) - 1
                        val start = course.startSection.coerceAtLeast(1)
                        val span = course.endSection.coerceAtLeast(start) - start + 1
                        if (start <= rowCount) {
                            CourseBlock(
                                course = course,
                                width = dayWidth,
                                height = cellHeight * span,
                                x = dayWidth * index,
                                y = cellHeight * (start - 1),
                                wide = wide,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun GridLines(rows: Int, cellHeight: Dp, color: Color) {
    val density = LocalDensity.current
    val rowPx = with(density) { cellHeight.toPx() }
    androidx.compose.foundation.Canvas(Modifier.fillMaxSize()) {
        val dayWidth = size.width / 7f
        for (i in 1 until 7) {
            drawLine(color.copy(alpha = 0.35f), start = androidx.compose.ui.geometry.Offset(dayWidth * i, 0f), end = androidx.compose.ui.geometry.Offset(dayWidth * i, size.height), strokeWidth = 1f)
        }
        for (i in 1 until rows) {
            drawLine(color.copy(alpha = 0.35f), start = androidx.compose.ui.geometry.Offset(0f, rowPx * i), end = androidx.compose.ui.geometry.Offset(size.width, rowPx * i), strokeWidth = 1f)
        }
    }
}

@Composable
private fun CourseBlock(course: Course, width: Dp, height: Dp, x: Dp, y: Dp, wide: Boolean) {
    val color = courseColor(course.color)
    Box(
        Modifier.offset(x = x, y = y).width(width).height(height).padding(2.dp)
            .clip(MaterialTheme.shapes.small)
            .background(color.copy(alpha = 0.14f)),
    ) {
        Box(Modifier.width(4.dp).fillMaxHeight().background(color))
        Column(Modifier.fillMaxSize().padding(start = 8.dp, end = 5.dp, top = 6.dp, bottom = 4.dp)) {
            Text(
                course.name,
                fontSize = if (wide) 11.5.sp else 10.5.sp,
                lineHeight = 14.sp,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = if (height > 120.dp) 3 else 2,
                overflow = TextOverflow.Ellipsis,
            )
            if (course.span > 1 || wide) {
                Spacer(Modifier.weight(1f))
                if (course.room.isNotBlank()) {
                    Text(course.room, fontSize = 8.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (wide && course.teacher.isNotBlank()) {
                    Text(course.teacher, fontSize = 8.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                }
            }
        }
    }
}
