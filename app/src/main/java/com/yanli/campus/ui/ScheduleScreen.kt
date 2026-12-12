@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.yanli.campus.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.School
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.semesterText
import com.yanli.campus.data.Course
import com.yanli.campus.data.ScheduleData
import com.yanli.campus.data.parseDate

private val sectionTimes = listOf(
    "08:00" to "08:45", "08:55" to "09:40", "10:00" to "10:45", "10:55" to "11:40",
    "14:00" to "14:45", "14:55" to "15:40", "16:00" to "16:45", "16:55" to "17:40",
    "19:00" to "19:45", "19:55" to "20:40", "20:50" to "21:35", "21:45" to "22:30",
)

private fun weekDateRange(startText: String, week: Int): String {
    val start = parseDate(startText) ?: return ""
    if (week < 1) return ""
    val monday = start.plusWeeks((week - 1).toLong())
    val sunday = monday.plusDays(6)
    return "%02d/%02d - %02d/%02d".format(
        monday.monthValue, monday.dayOfMonth, sunday.monthValue, sunday.dayOfMonth,
    )
}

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

    PageContainer(modifier = modifier, wide = wide) {
        PageHeader(
            title = "课表",
            subtitle = if (data == null) "还没有缓存，点击刷新获取"
            else listOfNotNull(data.profile?.displayName?.takeIf { it.isNotBlank() }, data.currentSemester?.label)
                .joinToString(" · ").ifBlank { "我的课表" },
            demo = vm.isDemo,
            loading = vm.loadingSchedule,
            onRefresh = if (vm.isDemo) null else ({ vm.refreshSchedule(data?.currentSemester?.value) }),
        )

        CampusCard(padding = 0) {
            Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 12.dp)) {
                Box {
                    Row(
                        Modifier.fillMaxWidth().clickable { menuOpen = true }.padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            Icons.Outlined.School,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.primary,
                            modifier = Modifier.size(18.dp),
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(
                            data?.currentSemester?.label ?: "选择学期",
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.onSurface,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f),
                        )
                        Icon(
                            Icons.Outlined.ExpandMore,
                            contentDescription = "切换学期",
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.size(20.dp),
                        )
                    }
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

                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        "第 $selectedWeek 周",
                        fontSize = 16.sp,
                        fontWeight = FontWeight.W700,
                        color = MaterialTheme.colorScheme.onSurface,
                    )
                    if (selectedWeek == data?.currentWeek) {
                        Spacer(Modifier.width(8.dp))
                        Badge("本周", MaterialTheme.colorScheme.primary)
                    }
                    val range = weekDateRange(data?.termStartDate.orEmpty(), selectedWeek)
                    if (range.isNotBlank()) {
                        Spacer(Modifier.width(10.dp))
                        Text(
                            range,
                            fontSize = 12.sp,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.5f),
                        )
                    }
                    Spacer(Modifier.weight(1f))
                    if (data != null && selectedWeek != data.currentWeek) {
                        TextButton(onClick = { selectedWeek = data.currentWeek.coerceAtLeast(1) }) {
                            Text("回到本周", fontSize = 13.sp)
                        }
                    }
                }
                Spacer(Modifier.height(6.dp))
                LazyRow(
                    state = weekListState,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    items(maxWeek) { index ->
                        val week = index + 1
                        val selected = week == selectedWeek
                        FilterChip(
                            selected = selected,
                            onClick = { selectedWeek = week },
                            label = {
                                Text(
                                    "$week",
                                    fontSize = 12.sp,
                                    fontWeight = if (selected) FontWeight.W700 else FontWeight.W400,
                                )
                            },
                            shape = MaterialTheme.shapes.small,
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f),
                                selectedLabelColor = MaterialTheme.colorScheme.primary,
                                labelColor = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.65f),
                            ),
                        )
                    }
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
                else -> {
                    val motion = MaterialTheme.motionScheme
                    val spatial = motion.defaultSpatialSpec<IntOffset>()
                    val effects = motion.defaultEffectsSpec<Float>()
                    AnimatedContent(
                        targetState = selectedWeek,
                        transitionSpec = {
                            val forward = targetState > initialState
                            val enter = if (forward) 1 else -1
                            (
                                slideInHorizontally(animationSpec = spatial) { width -> width / 10 * enter } +
                                    fadeIn(animationSpec = effects)
                                ) togetherWith (
                                slideOutHorizontally(animationSpec = spatial) { width -> -width / 14 * enter } +
                                    fadeOut(animationSpec = effects)
                                )
                        },
                        label = "week-content",
                    ) { week ->
                        CourseGrid(data, week, wide)
                    }
                }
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
        val timeWidth = 50.dp
        val dayWidth = (totalWidth - timeWidth) / 7
        val cellHeight = 64.dp
        val headerHeight = 42.dp
        val outline = MaterialTheme.colorScheme.outlineVariant
        val dark = MaterialTheme.colorScheme.onSurface.luminance() > 0.5f
        val rowCount = sections.size
        val today = LocalDate.now().dayOfWeek.value
        val highlightToday = week == data.currentWeek

        Column {
            Row(
                Modifier.fillMaxWidth().height(headerHeight)
                    .background(MaterialTheme.colorScheme.primary.copy(alpha = if (dark) 0.16f else 0.055f)),
            ) {
                Spacer(Modifier.width(timeWidth))
                days.forEach { day ->
                    val isToday = highlightToday && day.index == today
                    Box(Modifier.width(dayWidth).fillMaxHeight(), contentAlignment = Alignment.Center) {
                        Text(
                            day.label,
                            fontSize = 12.sp,
                            fontWeight = if (isToday) FontWeight.W800 else FontWeight.W600,
                            color = if (isToday) MaterialTheme.colorScheme.primary
                            else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.62f),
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
                            Text(
                                "${section.index}",
                                fontSize = 13.sp,
                                fontWeight = FontWeight.W700,
                                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f),
                            )
                            val start = section.start.take(5).ifBlank {
                                sectionTimes.getOrNull(section.index - 1)?.first.orEmpty()
                            }
                            if (start.isNotBlank()) {
                                Text(
                                    start,
                                    fontSize = 8.5.sp,
                                    lineHeight = 12.sp,
                                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.4f),
                                )
                            }
                        }
                    }
                }
                Box(Modifier.weight(1f).fillMaxHeight()) {
                    if (highlightToday && today in 1..7) {
                        Box(
                            Modifier.offset(x = dayWidth * (today - 1)).width(dayWidth).fillMaxHeight()
                                .background(MaterialTheme.colorScheme.primary.copy(alpha = if (dark) 0.07f else 0.035f)),
                        )
                    }
                    GridLines(rowCount, cellHeight, outline.copy(alpha = if (dark) 0.25f else 0.45f))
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
            drawLine(color, start = androidx.compose.ui.geometry.Offset(dayWidth * i, 0f), end = androidx.compose.ui.geometry.Offset(dayWidth * i, size.height), strokeWidth = 1f)
        }
        for (i in 1 until rows) {
            drawLine(color, start = androidx.compose.ui.geometry.Offset(0f, rowPx * i), end = androidx.compose.ui.geometry.Offset(size.width, rowPx * i), strokeWidth = 1f)
        }
    }
}

@Composable
private fun CourseBlock(course: Course, width: Dp, height: Dp, x: Dp, y: Dp, wide: Boolean) {
    val color = courseColor(course.color)
    Box(
        Modifier.offset(x = x, y = y).width(width).height(height).padding(2.dp)
            .clip(RoundedCornerShape(8.dp))
            .background(color.copy(alpha = 0.14f)),
    ) {
        Box(Modifier.width(3.dp).fillMaxHeight().background(color))
        Column(Modifier.fillMaxSize().padding(start = 6.dp, end = 4.dp, top = 5.dp, bottom = 3.dp)) {
            Text(
                course.name,
                fontSize = 11.sp,
                lineHeight = 13.sp,
                fontWeight = FontWeight.W700,
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = if (height > 190.dp) 4 else 3,
                overflow = TextOverflow.Ellipsis,
            )
            if (course.span > 1 && course.room.isNotBlank()) {
                Spacer(Modifier.height(3.dp))
                Text(
                    course.room,
                    fontSize = 9.sp,
                    lineHeight = 11.sp,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}
