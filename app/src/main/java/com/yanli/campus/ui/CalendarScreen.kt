package com.yanli.campus.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.School
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import coil.request.ImageRequest
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.semesterText
import com.yanli.campus.data.CalendarData

@Composable
fun CalendarScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val data = vm.calendar
    val schedule = vm.schedule
    val semesters = schedule?.semesters.orEmpty()
    var selectedSemester by remember(schedule?.currentSemester?.value) {
        mutableStateOf(schedule?.currentSemester)
    }
    var menuOpen by rememberSaveable { mutableStateOf(false) }
    val currentWeek = schedule?.currentWeek ?: 0
    val subtitle = if (currentWeek > 0) "当前第 $currentWeek 周 · 教学日历"
    else selectedSemester?.label?.let { semesterText(it, 16) } ?: "教学日历"
    val refresh: () -> Unit = { vm.refreshCalendar(semester = selectedSemester) }

    PageContainer(modifier = modifier, wide = wide, maxWidth = 1040.dp) {
        Row(
            Modifier.fillMaxWidth().padding(bottom = 16.dp),
            verticalAlignment = Alignment.Top,
        ) {
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        "校历",
                        fontSize = 20.sp,
                        lineHeight = 26.sp,
                        fontWeight = FontWeight.W800,
                        color = MaterialTheme.colorScheme.onBackground,
                    )
                    if (vm.isDemo) {
                        Spacer(Modifier.width(8.dp))
                        DemoBadge()
                    }
                }
                Spacer(Modifier.height(3.dp))
                Text(
                    subtitle,
                    fontSize = 13.sp,
                    lineHeight = 18.sp,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                if (semesters.isNotEmpty()) {
                    Spacer(Modifier.height(10.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.School, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(17.dp))
                        Spacer(Modifier.width(7.dp))
                        Box(Modifier.weight(1f)) {
                            Row(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                                    .clickable { menuOpen = true }
                                    .padding(vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    semesterText(selectedSemester?.label.orEmpty(), 20),
                                    modifier = Modifier.weight(1f),
                                    fontSize = 13.sp,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    color = MaterialTheme.colorScheme.onSurface,
                                )
                                Icon(Icons.Outlined.ExpandMore, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(18.dp))
                            }
                            DropdownMenu(
                                expanded = menuOpen,
                                onDismissRequest = { menuOpen = false },
                                modifier = Modifier.widthIn(min = 220.dp, max = 360.dp).heightIn(max = 320.dp),
                            ) {
                                semesters.forEach { sem ->
                                    DropdownMenuItem(
                                        text = { Text(sem.label, fontSize = 13.sp) },
                                        onClick = {
                                            menuOpen = false
                                            selectedSemester = sem
                                            vm.refreshCalendar(semester = sem)
                                        },
                                    )
                                }
                            }
                        }
                        if (vm.loadingCalendar) {
                            Spacer(Modifier.width(8.dp))
                            CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp)
                        }
                    }
                }
            }
            if (!vm.isDemo) {
                IconButton(onClick = refresh, enabled = !vm.loadingCalendar) {
                    Icon(Icons.Outlined.Refresh, "刷新", tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }

        when {
            vm.loadingCalendar && data == null -> CampusCard { LoadingBlock("正在读取校历…") }
            data == null -> CampusCard {
                CalendarStatus(
                    title = if (vm.calendarError.isBlank()) "还没有校历数据" else "校历加载失败",
                    message = vm.calendarError.ifBlank { "点击刷新从教务系统获取，之后打开直接使用本地缓存" },
                    action = if (vm.calendarError.isBlank()) "获取校历" else "重试",
                    onAction = refresh,
                )
            }
            else -> {
                if (vm.calendarError.isNotBlank()) {
                    CalendarErrorBanner(vm.calendarError, refresh)
                    Spacer(Modifier.height(10.dp))
                }
                when {
                    data.kind == "image" && data.imageUrl.isNotBlank() -> ImageCard(vm, data)
                    data.kind == "file" && data.remoteUrl.isNotBlank() -> FileCard(data)
                    data.rows.isEmpty() && data.officialUrl.isBlank() -> CampusCard { EmptyBlock("校历暂无内容") }
                    else -> TableCard(data, currentWeek, wide)
                }
            }
        }
    }
}

@Composable
private fun CalendarStatus(title: String, message: String, action: String, onAction: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 34.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(
            Icons.Outlined.CalendarMonth,
            null,
            tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
            modifier = Modifier.size(42.dp),
        )
        Spacer(Modifier.height(12.dp))
        Text(title, fontSize = 16.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(6.dp))
        Text(
            message,
            fontSize = 13.sp,
            lineHeight = 20.sp,
            textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Spacer(Modifier.height(16.dp))
        OutlinedButton(onClick = onAction) { Text(action, fontSize = 13.sp) }
    }
}

@Composable
private fun CalendarErrorBanner(message: String, onRetry: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
            .background(MaterialTheme.colorScheme.errorContainer.copy(alpha = 0.55f))
            .padding(start = 12.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(message, Modifier.weight(1f), fontSize = 12.5.sp, color = MaterialTheme.colorScheme.error)
        TextButton(onClick = onRetry) { Text("重试", fontSize = 12.5.sp) }
    }
}

@Composable
private fun TableCard(data: CalendarData, currentWeek: Int, wide: Boolean) {
    val vacationRows = data.rows.filter(::isVacationRow)
    CampusCard(padding = 0) {
        Column(Modifier.fillMaxWidth().padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 10.dp)) {
            Text(data.title, style = MaterialTheme.typography.titleMedium)
            if (data.termStartDate.isNotBlank()) {
                Spacer(Modifier.height(4.dp))
                Text(
                    if (data.officialUrl.contains("jiaowu.yitsd.edu.cn")) {
                        "依据学校教务处公开校历整理 · 开学 ${data.termStartDate}"
                    } else {
                        "开学 ${data.termStartDate}"
                    },
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            if (data.holidayDates.isNotEmpty() || vacationRows.isNotEmpty()) {
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.CalendarMonth, null, tint = MaterialTheme.colorScheme.secondary, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(5.dp))
                    Text(
                        "紫色日期 = 法定假期 · 绿色行 = 寒暑假",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }

        CalendarTable(data, currentWeek, wide)
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun CalendarTable(data: CalendarData, currentWeek: Int, wide: Boolean) {
    if (data.columns.isEmpty() || data.rows.isEmpty()) {
        Box(Modifier.fillMaxWidth().padding(24.dp), contentAlignment = Alignment.Center) {
            Text("校历暂无内容", fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        return
    }
    if (wide) {
        Column(Modifier.fillMaxWidth()) { CalendarTableBody(data, currentWeek, Modifier.fillMaxWidth()) }
    } else {
        Box(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
            CalendarTableBody(data, currentWeek, Modifier.width(760.dp))
        }
    }
}

/** 周次窄、每天等宽、备注放宽，与主线 DataTable 的列宽观感一致。 */
private fun columnWeight(columns: Int, index: Int): Float = when {
    index == 0 -> 0.75f
    index == columns - 1 -> 1.9f
    else -> 1f
}

@Composable
private fun CalendarTableBody(data: CalendarData, currentWeek: Int, modifier: Modifier) {
    val columns = data.columns.size
    Column(modifier) {
        Row(
            Modifier.fillMaxWidth()
                .background(MaterialTheme.colorScheme.surfaceContainerHigh)
                .padding(vertical = 11.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            data.columns.forEachIndexed { i, column ->
                Text(
                    column,
                    modifier = Modifier.weight(columnWeight(columns, i)).padding(horizontal = 8.dp),
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = if (i == 0) TextAlign.Center else TextAlign.Start,
                    maxLines = 1,
                )
            }
        }
        data.rows.forEachIndexed { index, row ->
            val current = isCurrentWeek(row, currentWeek)
            val vacation = isVacationRow(row)
            val hasHolidayText = row.any { Regex("假期|寒假|暑假").containsMatchIn(it) }
            val rowColor = when {
                vacation -> MaterialTheme.colorScheme.tertiaryContainer.copy(alpha = 0.55f)
                current -> MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.55f)
                else -> Color.Transparent
            }
            Row(
                Modifier.fillMaxWidth().background(rowColor).padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                row.forEachIndexed { c, cell ->
                    val holiday = c > 0 && data.holidayDates.contains(cell)
                    val note = c == row.lastIndex && hasHolidayText
                    val emphasis = holiday || note || (current && c == 0)
                    val color = when {
                        holiday -> MaterialTheme.colorScheme.onSecondaryContainer
                        note -> MaterialTheme.colorScheme.tertiary
                        current && c == 0 -> MaterialTheme.colorScheme.primary
                        else -> MaterialTheme.colorScheme.onSurface.copy(alpha = 0.78f)
                    }
                    val weight = columnWeight(columns, c)
                    if (holiday) {
                        Box(Modifier.weight(weight).padding(horizontal = 8.dp), contentAlignment = Alignment.CenterStart) {
                            Box(
                                Modifier.clip(RoundedCornerShape(6.dp))
                                    .background(MaterialTheme.colorScheme.secondaryContainer)
                                    .padding(horizontal = 5.dp, vertical = 2.dp),
                            ) {
                                Text(
                                    cell,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = color,
                                    maxLines = 1,
                                )
                            }
                        }
                    } else {
                        Box(Modifier.weight(weight).padding(horizontal = 8.dp)) {
                            Text(
                                cell,
                                fontSize = 12.5.sp,
                                fontWeight = if (emphasis) FontWeight.Bold else FontWeight.Normal,
                                color = color,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                                textAlign = if (c == 0) TextAlign.Center else TextAlign.Start,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                    }
                }
            }
            if (index != data.rows.lastIndex) {
                HorizontalDivider(color = MaterialTheme.colorScheme.outline.copy(alpha = 0.3f), thickness = 0.6.dp)
            }
        }
    }
}

@Composable
private fun ImageCard(vm: AppViewModel, data: CalendarData) {
    val context = LocalContext.current
    val request = remember(data.imageUrl) {
        ImageRequest.Builder(context)
            .data(data.imageUrl)
            .addHeader("Cookie", vm.cookieHeader())
            .addHeader("Referer", "https://jwxt.yitsd.edu.cn/")
            .build()
    }
    CampusCard(padding = 0) {
        Column(Modifier.fillMaxWidth().padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 10.dp)) {
            Text(data.title, style = MaterialTheme.typography.titleMedium)
        }
        Box(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.25f))) {
            AsyncImage(
                model = request,
                contentDescription = "校历",
                modifier = Modifier.fillMaxWidth(),
                contentScale = ContentScale.FillWidth,
            )
        }
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun FileCard(data: CalendarData) {
    val context = LocalContext.current
    CampusCard {
        Column(Modifier.fillMaxWidth().padding(vertical = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(Icons.Outlined.Description, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(46.dp))
            Spacer(Modifier.height(12.dp))
            Text(
                data.title.ifBlank { "校历文件" },
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                "教务系统返回的是附件。受登录态限制，附件需在已登录的浏览器中下载；可直接在电脑浏览器打开教务系统「校历」页面查看。",
                fontSize = 12.5.sp,
                lineHeight = 20.sp,
                textAlign = TextAlign.Center,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(14.dp))
            OutlinedButton(
                onClick = {
                    val url = data.remoteUrl
                    runCatching {
                        context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                    }
                },
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
            ) { Text("打开附件", fontSize = 12.5.sp) }
        }
    }
}

private fun isCurrentWeek(row: List<String>, currentWeek: Int): Boolean {
    if (currentWeek <= 0 || row.isEmpty()) return false
    val match = Regex("第\\s*(\\d{1,2})\\s*周").find(row.first()) ?: return false
    return match.groupValues[1].toIntOrNull() == currentWeek
}

private fun isVacationRow(row: List<String>): Boolean = row.any { Regex("寒假|暑假").containsMatchIn(it) }