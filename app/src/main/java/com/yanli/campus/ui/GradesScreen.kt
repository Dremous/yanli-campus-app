package com.yanli.campus.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoGraph
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.semesterText
import com.yanli.campus.data.GradeRecord

@Composable
fun GradesScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val data = vm.grades
    val records = remember(data?.records) { effectiveRecords(data?.records.orEmpty()) }
    val gpa = remember(records) {
        val weighted = records.filter { it.gradePoint != null || it.score != null }
        val credits = weighted.sumOf { it.credits }
        if (credits <= 0) 0.0 else weighted.sumOf { (it.gradePoint ?: ((it.score ?: 0.0) - 50) / 10).coerceIn(0.0, 5.0) * it.credits } / credits
    }
    val earned = records.filter { it.passed }.sumOf { it.credits }
    val passed = records.count { it.passed }
    val terms = records.map { it.termLabel }.filter { it.isNotBlank() }.distinct()
    var filter by remember { mutableStateOf("全部") }
    val visible = if (filter == "全部") records else records.filter { it.termLabel == filter }
    val plan = vm.plan
    val required = plan?.totalCredits ?: 0.0
    val effectiveEarned = if ((plan?.earnedCredits ?: 0.0) > 0) plan!!.earnedCredits else earned

    PageContainer(modifier = modifier, wide = wide) {
        PageHeader(
            title = "成绩",
            subtitle = "${records.size} 门课程 · 学分绩点与学业规划",
            demo = vm.isDemo,
            loading = vm.loadingGrades,
            onRefresh = if (vm.isDemo) null else ({ vm.refreshGrades(); vm.refreshPlan() }),
        )

        if (vm.loadingGrades && data == null) {
            CampusCard { LoadingBlock("正在读取成绩…") }
        } else if (vm.gradesError.isNotBlank() && data == null) {
            CampusCard { ErrorBlock(vm.gradesError) { vm.refreshGrades() } }
        } else {
            BoxWithConstraints(Modifier.fillMaxWidth()) {
                if (maxWidth >= 560.dp) {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        MetricCard(
                            "平均绩点", String.format("%.2f", gpa), "满绩 5.0",
                            MaterialTheme.colorScheme.primaryContainer,
                            MaterialTheme.colorScheme.onPrimaryContainer,
                            Modifier.weight(1f),
                        )
                        MetricCard(
                            "已获学分", formatCredits(effectiveEarned), "通过 ${passed} 门",
                            MaterialTheme.colorScheme.tertiaryContainer,
                            MaterialTheme.colorScheme.onTertiaryContainer,
                            Modifier.weight(1f),
                        )
                        MetricCard(
                            "课程数", records.size.toString(), "含重修记录",
                            MaterialTheme.colorScheme.secondaryContainer,
                            MaterialTheme.colorScheme.onSecondaryContainer,
                            Modifier.weight(1f),
                        )
                    }
                } else {
                    CampusCard(padding = 12) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            CompactMetric("平均绩点", String.format("%.2f", gpa), "满绩 5.0", MaterialTheme.colorScheme.primary, Modifier.weight(1f))
                            MetricDivider()
                            CompactMetric("已获学分", formatCredits(effectiveEarned), "通过 ${passed} 门", MaterialTheme.colorScheme.tertiary, Modifier.weight(1f))
                            MetricDivider()
                            CompactMetric("课程数", records.size.toString(), "含重修记录", MaterialTheme.colorScheme.secondary, Modifier.weight(1f))
                        }
                    }
                }
            }

            Spacer(Modifier.height(14.dp))
            StudyPlanCard(
                required = required,
                earned = effectiveEarned,
                loading = vm.loadingPlan,
                error = vm.planError,
                demo = vm.isDemo,
                onRefresh = { vm.refreshPlan() },
            )

            Spacer(Modifier.height(16.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("课程成绩", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.weight(1f))
                if (records.isNotEmpty()) Badge("按学分加权", MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Spacer(Modifier.height(10.dp))
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                listOf("全部").plus(terms).forEach { term ->
                    FilterChip(
                        selected = filter == term,
                        onClick = { filter = term },
                        label = {
                            Text(
                                if (term.isBlank()) "未标注学期" else semesterText(term, 12),
                                style = MaterialTheme.typography.labelMedium,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        },
                        shape = CircleShape,
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = MaterialTheme.colorScheme.secondaryContainer,
                            selectedLabelColor = MaterialTheme.colorScheme.onSecondaryContainer,
                        ),
                    )
                }
            }
            Spacer(Modifier.height(12.dp))

            if (visible.isEmpty()) {
                CampusCard { EmptyBlock(if (records.isEmpty()) "暂无成绩记录" else "该学期没有成绩") }
            } else {
                val groups = visible.groupBy { it.termLabel }
                groups.forEach { (term, list) ->
                    if (filter == "全部" && term.isNotBlank()) {
                        Text(
                            term,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(top = 4.dp, bottom = 8.dp),
                        )
                    }
                    if (wide) {
                        list.chunked(2).forEach { row ->
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                                row.forEach { record -> GradeCard(record, Modifier.weight(1f)) }
                                if (row.size == 1) Spacer(Modifier.weight(1f))
                            }
                            Spacer(Modifier.height(10.dp))
                        }
                    } else {
                        list.forEach { record ->
                            GradeCard(record, Modifier.fillMaxWidth())
                            Spacer(Modifier.height(10.dp))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CompactMetric(
    label: String,
    value: String,
    hint: String,
    tint: Color,
    modifier: Modifier = Modifier,
) {
    Column(modifier.padding(vertical = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.height(4.dp))
        Text(value, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold, color = tint)
        Spacer(Modifier.height(2.dp))
        Text(hint, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
    }
}

@Composable
private fun MetricDivider() {
    Box(Modifier.width(1.dp).height(46.dp).background(MaterialTheme.colorScheme.outlineVariant))
}

@Composable
private fun MetricCard(
    label: String,
    value: String,
    note: String,
    containerColor: Color,
    contentColor: Color,
    modifier: Modifier = Modifier,
) {
    CampusCard(modifier = modifier, padding = 14, containerColor = containerColor, contentColor = contentColor) {
        Text(
            label,
            style = MaterialTheme.typography.labelMedium,
            color = contentColor.copy(alpha = 0.8f),
            maxLines = 1,
        )
        Spacer(Modifier.height(6.dp))
        Text(
            value,
            style = MaterialTheme.typography.headlineSmall,
            fontWeight = FontWeight.Bold,
            color = contentColor,
            maxLines = 1,
        )
        Spacer(Modifier.height(2.dp))
        Text(
            note,
            style = MaterialTheme.typography.labelSmall,
            color = contentColor.copy(alpha = 0.7f),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun StudyPlanCard(required: Double, earned: Double, loading: Boolean, error: String, demo: Boolean, onRefresh: () -> Unit) {
    val ratio = if (required > 0) (earned / required).coerceIn(0.0, 1.0).toFloat() else 0f
    val gap = (required - earned).coerceAtLeast(0.0)
    CampusCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconBadge(Icons.Outlined.AutoGraph, size = 36)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("学业规划", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Text("毕业学分要求与完成进度", fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            if (!demo) {
                TextButton(onClick = onRefresh, enabled = !loading) {
                    if (loading) CircularProgressIndicator(Modifier.size(14.dp), strokeWidth = 2.dp)
                    else {
                        Icon(Icons.Outlined.Refresh, null, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("同步", fontSize = 11.sp)
                    }
                }
            }
        }
        Spacer(Modifier.height(14.dp))
        if (required <= 0) {
            Text(
                if (error.isNotBlank()) "未能读取培养方案：$error" else "尚未读取毕业学分要求",
                fontSize = 11.sp,
                color = if (error.isNotBlank()) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(8.dp))
            Text("登录教务后会自动读取“学业情况”页的培养方案总学分", fontSize = 10.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        } else {
            Row(verticalAlignment = Alignment.Bottom) {
                Text(formatCredits(earned), style = MaterialTheme.typography.headlineMedium, color = MaterialTheme.colorScheme.tertiary)
                Text(" / ${formatCredits(required)} 学分", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(bottom = 4.dp))
                Spacer(Modifier.weight(1f))
                Text("${(ratio * 100).toInt()}%", style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary)
            }
            Spacer(Modifier.height(8.dp))
            LinearProgressIndicator(
                progress = { ratio },
                modifier = Modifier.fillMaxWidth().height(7.dp).clip(RoundedCornerShape(50)),
                color = MaterialTheme.colorScheme.primary,
                trackColor = MaterialTheme.colorScheme.surfaceContainerHighest,
            )
            Spacer(Modifier.height(10.dp))
            Row {
                Text("还差 ${formatCredits(gap)} 学分", fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.weight(1f))
                Text("已修 ${formatCredits(earned)} 学分", fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun GradeCard(record: GradeRecord, modifier: Modifier = Modifier) {
    CampusCard(modifier = modifier, padding = 14) {
        Row(verticalAlignment = Alignment.Top) {
            val (scoreContainer, scoreContent) = gradeTone(record.score)
            Surface(
                modifier = Modifier.size(46.dp),
                shape = CircleShape,
                color = scoreContainer,
                contentColor = scoreContent,
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Text(
                        record.scoreText,
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                    )
                }
            }
            Spacer(Modifier.width(11.dp))
            Column(Modifier.weight(1f)) {
                Text(record.courseName, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Spacer(Modifier.height(3.dp))
                Text(
                    listOf(record.courseType.ifBlank { "课程" }, "${formatCredits(record.credits)} 学分", record.teacher.ifBlank { "" })
                        .filter { it.isNotBlank() }.joinToString(" · "),
                    fontSize = 9.5.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Spacer(Modifier.width(8.dp))
            Column(horizontalAlignment = Alignment.End) {
                Text("绩点 ${record.gradePoint?.let { String.format("%.1f", it) } ?: "—"}", fontSize = 10.sp, fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (record.degreeCourse) {
                    Spacer(Modifier.height(4.dp))
                    Badge("学位课", MaterialTheme.colorScheme.tertiary)
                }
            }
        }
    }
}

private fun effectiveRecords(records: List<GradeRecord>): List<GradeRecord> {
    return records.groupBy { "${it.termLabel}|${it.courseCode.ifBlank { it.courseName }}" }.map { (_, list) ->
        list.maxByOrNull { (it.score ?: 0.0) * 100 + (it.gradePoint ?: 0.0) } ?: list.first()
    }.sortedWith(compareByDescending<GradeRecord> { it.termLabel }.thenByDescending { it.score ?: 0.0 })
}
