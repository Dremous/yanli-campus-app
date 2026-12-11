package com.yanli.campus.ui

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.material.icons.outlined.Badge
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.outlined.School
import androidx.compose.material.icons.outlined.SystemUpdate
import androidx.compose.material.icons.outlined.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.Profile

@Composable
fun ProfileScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val profile = vm.profile ?: return
    val context = LocalContext.current
    var showTermDialog by remember { mutableStateOf(false) }
    var showLogoutDialog by remember { mutableStateOf(false) }
    var showClearCacheDialog by remember { mutableStateOf(false) }
    val records = vm.grades?.records.orEmpty()
    val earned = vm.plan?.earnedCredits?.takeIf { it > 0 } ?: records.filter { it.passed }.sumOf { it.credits }
    val passed = records.count { it.passed }

    PageContainer(modifier = modifier, wide = wide, maxWidth = 760.dp) {
        Row(Modifier.fillMaxWidth().padding(bottom = 16.dp), verticalAlignment = Alignment.Top) {
            Text(
                "我的",
                modifier = Modifier.weight(1f),
                fontSize = 20.sp,
                lineHeight = 26.sp,
                fontWeight = FontWeight.W800,
                color = MaterialTheme.colorScheme.onBackground,
            )
            if (vm.isDemo) DemoBadge()
        }

        CampusCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Avatar(profile.displayName, 56)
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(profile.displayName.ifBlank { "未命名" }, fontSize = 20.sp, fontWeight = FontWeight.W700)
                        if (vm.isDemo) {
                            Spacer(Modifier.width(8.dp))
                            Badge("演示", MaterialTheme.colorScheme.tertiary)
                        }
                    }
                    Spacer(Modifier.height(3.dp))
                    Text(
                        listOf(profile.xh, profile.college, profile.major).filter { it.isNotBlank() }.joinToString(" · ").ifBlank { "学号未读取" },
                        fontSize = 10.5.sp,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                Icon(
                    Icons.Outlined.VerifiedUser,
                    null,
                    tint = MaterialTheme.colorScheme.primary.copy(alpha = 0.7f),
                    modifier = Modifier.size(22.dp),
                )
            }
            Spacer(Modifier.height(16.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                MiniStat("已修学分", formatCredits(earned), Modifier.weight(1f))
                MiniStat("通过课程", passed.toString(), Modifier.weight(1f))
                MiniStat("绩点", String.format("%.2f", averageGpa(records)), Modifier.weight(1f))
            }
        }

        Spacer(Modifier.height(14.dp))
        CampusCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconBadge(Icons.Outlined.School, size = 36)
                Spacer(Modifier.width(10.dp))
                Text("学籍信息", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
            }
            Spacer(Modifier.height(12.dp))
            val items = listOf(
                "学院" to profile.college,
                "专业" to profile.major,
                "班级" to profile.className,
                "年级" to profile.gradeYear,
                "入学日期" to profile.enrollmentDate,
                "学籍状态" to profile.studentStatus,
                "性别" to profile.gender,
            ).filter { it.second.isNotBlank() }
            if (items.isEmpty()) {
                Text("教务系统未返回学籍信息", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            } else {
                items.chunked(2).forEach { row ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        row.forEach { (label, value) ->
                            Column(Modifier.weight(1f)) {
                                Text(label, fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(value, fontSize = 11.5.sp, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                        }
                        if (row.size == 1) Spacer(Modifier.weight(1f))
                    }
                }
            }
        }

        Spacer(Modifier.height(14.dp))
        CampusCard(padding = 0) {
            SettingHeader("外观")
            Column(Modifier.padding(horizontal = 16.dp, vertical = 4.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("system" to "跟随系统", "light" to "浅色", "dark" to "深色").forEach { (mode, label) ->
                        FilterChip(
                            selected = vm.themeMode == mode,
                            onClick = { vm.setTheme(mode) },
                            label = {
                                Text(label, style = MaterialTheme.typography.labelMedium, maxLines = 1)
                            },
                            modifier = Modifier.weight(1f),
                            shape = CircleShape,
                            colors = FilterChipDefaults.filterChipColors(
                                selectedContainerColor = MaterialTheme.colorScheme.secondaryContainer,
                                selectedLabelColor = MaterialTheme.colorScheme.onSecondaryContainer,
                            ),
                        )
                    }
                }
                Spacer(Modifier.height(10.dp))
            }

            HorizontalDividerSoft()
            SettingRow(Icons.Outlined.CalendarMonth, "开学日期", vm.termStart.ifBlank { "未设置" }) { showTermDialog = true }
            HorizontalDividerSoft()
            SettingRow(Icons.Outlined.DeleteOutline, "清除缓存", "课表、校历、成绩") { showClearCacheDialog = true }
            HorizontalDividerSoft()
            SettingRow(Icons.Outlined.SystemUpdate, "检查更新", if (vm.checkingUpdate) "检查中…" else (vm.updateMessage.ifBlank { "v${AppViewModel.APP_VERSION}" })) { vm.checkUpdate() }
            HorizontalDividerSoft()
            SettingRow(Icons.Outlined.Info, "关于烟理校园", "v${AppViewModel.APP_VERSION}") {
                runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/Dremous/yanli-campus-app"))) }
            }
        }

        if (vm.updateMessage.isNotBlank()) {
            Spacer(Modifier.height(8.dp))
            Text(vm.updateMessage, fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 4.dp))
        }

        Spacer(Modifier.height(16.dp))
        OutlinedButton(
            onClick = { showLogoutDialog = true },
            modifier = Modifier.fillMaxWidth().height(46.dp),
            shape = RoundedCornerShape(13.dp),
            colors = androidx.compose.material3.ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error),
        ) {
            Icon(Icons.AutoMirrored.Outlined.Logout, null, modifier = Modifier.size(17.dp))
            Spacer(Modifier.width(6.dp))
            Text(if (vm.isDemo) "退出演示" else "退出登录", fontSize = 13.sp)
        }
        Spacer(Modifier.height(8.dp))
        Text(
            "账号密码由 Android 加密存储保护，仅用于本人教务查询",
            modifier = Modifier.fillMaxWidth(),
            fontSize = 9.5.sp,
            color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
            textAlign = androidx.compose.ui.text.style.TextAlign.Center,
        )
        Spacer(Modifier.height(12.dp))
    }

    if (showTermDialog) {
        TermStartDialog(vm, onDismiss = { showTermDialog = false })
    }
    if (showClearCacheDialog) {
        AlertDialog(
            onDismissRequest = { showClearCacheDialog = false },
            shape = MaterialTheme.shapes.extraLarge,
            containerColor = MaterialTheme.colorScheme.surfaceContainerHigh,
            title = { Text("清除本地缓存？", style = MaterialTheme.typography.titleLarge) },
            text = {
                Text(
                    "课表、校历、成绩与学业规划的本地缓存会被删除，随后重新从教务系统拉取。账号、密码与电费绑定不受影响。",
                    style = MaterialTheme.typography.bodyMedium,
                )
            },
            confirmButton = {
                TextButton(onClick = { showClearCacheDialog = false; vm.clearCache() }) {
                    Text("清除", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { showClearCacheDialog = false }) { Text("取消") }
            },
        )
    }
    if (showLogoutDialog) {
        AlertDialog(
            onDismissRequest = { showLogoutDialog = false },
            title = { Text(if (vm.isDemo) "退出演示？" else "退出登录？") },
            text = { Text("本机保存的账号、课表、成绩与电费绑定将被清除。", fontSize = 12.5.sp) },
            confirmButton = {
                TextButton(onClick = { showLogoutDialog = false; vm.logout() }) {
                    Text("退出", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { showLogoutDialog = false }) { Text("取消") } },
        )
    }
}

@Composable
private fun MiniStat(label: String, value: String, modifier: Modifier = Modifier) {
    Column(
        modifier.clip(MaterialTheme.shapes.small).background(MaterialTheme.colorScheme.surfaceContainerHighest)
            .padding(vertical = 9.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.primary)
        Spacer(Modifier.height(2.dp))
        Text(label, fontSize = 9.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun SettingHeader(text: String) {
    Text(
        text,
        fontSize = 10.5.sp,
        fontWeight = FontWeight.Medium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(start = 16.dp, top = 14.dp, bottom = 6.dp),
    )
}

@Composable
private fun SettingRow(icon: ImageVector, title: String, trailing: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(19.dp))
        Spacer(Modifier.width(12.dp))
        Text(title, fontSize = 12.5.sp, modifier = Modifier.weight(1f))
        Text(trailing, fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(150.dp), textAlign = androidx.compose.ui.text.style.TextAlign.End)
        Spacer(Modifier.width(4.dp))
        Icon(Icons.Outlined.ChevronRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f), modifier = Modifier.size(17.dp))
    }
}

@Composable
private fun HorizontalDividerSoft() {
    androidx.compose.material3.HorizontalDivider(
        modifier = Modifier.padding(horizontal = 16.dp),
        color = MaterialTheme.colorScheme.outlineVariant,
    )
}

@Composable
private fun TermStartDialog(vm: AppViewModel, onDismiss: () -> Unit) {
    var text by remember { mutableStateOf(vm.termStart) }
    var error by remember { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    AlertDialog(
        onDismissRequest = onDismiss,
        shape = MaterialTheme.shapes.extraLarge,
        containerColor = MaterialTheme.colorScheme.surfaceContainerHigh,
        title = { Text("设置开学日期", style = MaterialTheme.typography.titleLarge) },
        text = {
            Column {
                Text(
                    "用于计算当前教学周，支持 2026-08-31、2026/8/31、2026年8月31日",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = text,
                    onValueChange = { text = it; error = "" },
                    placeholder = { Text("2026-08-31") },
                    singleLine = true,
                    isError = error.isNotBlank(),
                    shape = MaterialTheme.shapes.small,
                    modifier = Modifier.fillMaxWidth().focusRequester(focus),
                )
                if (error.isNotBlank()) {
                    Spacer(Modifier.height(6.dp))
                    Text(error, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.error)
                }
            }
        },
        confirmButton = {
            TextButton(onClick = {
                when {
                    text.isBlank() -> error = "请输入开学日期"
                    vm.updateTermStart(text) -> onDismiss()
                    else -> error = "日期无效，请检查年月日是否正确"
                }
            }) { Text("保存") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("取消") } },
    )
}

private fun averageGpa(records: List<com.yanli.campus.data.GradeRecord>): Double {
    val weighted = records.filter { it.gradePoint != null || it.score != null }
    val credits = weighted.sumOf { it.credits }
    if (credits <= 0) return 0.0
    return weighted.sumOf { (it.gradePoint ?: (((it.score ?: 0.0) - 50) / 10)).coerceIn(0.0, 5.0) * it.credits } / credits
}
