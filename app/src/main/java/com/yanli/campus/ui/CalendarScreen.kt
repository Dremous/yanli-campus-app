package com.yanli.campus.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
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

@Composable
fun CalendarScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val data = vm.calendar
    Column(
        modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(horizontal = if (wide) 28.dp else 16.dp, vertical = 20.dp),
    ) {
        PageHeader(
            title = "校历",
            subtitle = data?.title?.takeIf { it.isNotBlank() } ?: "教学周安排与假期",
            demo = vm.isDemo,
            loading = vm.loadingCalendar,
            onRefresh = if (vm.isDemo) null else ({ vm.refreshCalendar() }),
        )

        CampusCard(padding = 16) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(
                        vm.schedule?.currentSemester?.label ?: "当前学期",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                    )
                    if (data?.termStartDate?.isNotBlank() == true) {
                        Spacer(Modifier.height(3.dp))
                        Text("开学日期 ${data.termStartDate}", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                Badge(if (data?.kind == "image") "校历图片" else "教学周历", SeedBlue)
            }
            if (data != null && data.warning.isNotBlank()) {
                Spacer(Modifier.height(10.dp))
                Text(
                    data.warning,
                    fontSize = 10.5.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                        .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.6f))
                        .padding(horizontal = 10.dp, vertical = 7.dp),
                )
            }
            Spacer(Modifier.height(14.dp))
            when {
                vm.loadingCalendar && data == null -> LoadingBlock("正在读取校历…")
                vm.calendarError.isNotBlank() && data == null -> ErrorBlock(vm.calendarError) { vm.refreshCalendar() }
                data == null -> EmptyBlock("暂无校历数据")
                data.kind == "image" && data.imageUrl.isNotBlank() -> {
                    val context = LocalContext.current
                    val request = remember(data.imageUrl) {
                        ImageRequest.Builder(context)
                            .data(data.imageUrl)
                            .addHeader("Cookie", vm.cookieHeader())
                            .addHeader("Referer", "https://jwxt.yitsd.edu.cn/")
                            .build()
                    }
                    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(MaterialTheme.colorScheme.surfaceVariant)) {
                        AsyncImage(
                            model = request,
                            contentDescription = "校历",
                            modifier = Modifier.fillMaxWidth(),
                            contentScale = ContentScale.FillWidth,
                        )
                    }
                }
                data.kind == "file" && data.remoteUrl.isNotBlank() -> {
                    val context = LocalContext.current
                    TextButton(onClick = {
                        runCatching { context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(data.remoteUrl))) }
                    }) { Text("打开校历文件", fontSize = 12.sp) }
                }
                data.rows.isEmpty() && data.officialUrl.isBlank() -> EmptyBlock("校历暂无内容")
                else -> {
                    if (data.rows.isNotEmpty()) CalendarTable(data.columns, data.rows, wide)
                    if (data.officialUrl.isNotBlank()) {
                        val context = LocalContext.current
                        Spacer(Modifier.height(6.dp))
                        TextButton(onClick = {
                            val url = data.officialUrl
                            runCatching {
                                context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                            }
                        }) { Text("打开教务处官方校历", fontSize = 12.sp) }
                    }
                }
            }
        }
        if (vm.calendarError.isNotBlank() && data != null) {
            Spacer(Modifier.height(10.dp))
            Text(vm.calendarError, fontSize = 11.sp, color = MaterialTheme.colorScheme.error)
        }
    }
}

@Composable
private fun CalendarTable(columns: List<String>, rows: List<List<String>>, wide: Boolean) {
    if (wide) {
        CalendarTableContent(columns, rows, Modifier.fillMaxWidth())
    } else {
        Box(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())) {
            CalendarTableContent(columns, rows, Modifier.width(620.dp))
        }
    }
}

@Composable
private fun CalendarTableContent(columns: List<String>, rows: List<List<String>>, modifier: Modifier) {
    Column(modifier.clip(RoundedCornerShape(10.dp))) {
        Row(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant).padding(vertical = 10.dp)) {
            columns.forEachIndexed { i, col ->
                Text(
                    col,
                    modifier = Modifier.weight(if (i == 0) 1f else 2f).padding(horizontal = 10.dp),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = if (i == 0) TextAlign.Center else TextAlign.Start,
                )
            }
        }
        rows.forEachIndexed { index, row ->
            Row(
                Modifier.fillMaxWidth()
                    .background(if (index % 2 == 0) Color.Transparent else MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.35f))
                    .padding(vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                for (i in columns.indices) {
                    val value = row.getOrElse(i) { "" }
                    Text(
                        value,
                        modifier = Modifier.weight(if (i == 0) 1f else 2f).padding(horizontal = 10.dp),
                        fontSize = 11.sp,
                        color = if (value.contains("本周")) SeedBlue else MaterialTheme.colorScheme.onSurface,
                        fontWeight = if (value.contains("本周")) FontWeight.Medium else FontWeight.Normal,
                        textAlign = if (i == 0) TextAlign.Center else TextAlign.Start,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            if (index != rows.lastIndex) HorizontalDivider(color = MaterialTheme.colorScheme.outline.copy(alpha = 0.35f))
        }
    }
}
