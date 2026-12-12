package com.yanli.campus.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.outlined.Badge
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.CleaningServices
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.PrivacyTip
import androidx.compose.material.icons.outlined.SystemUpdate
import androidx.compose.material.icons.outlined.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.data.AppViewModel

@Composable
fun ProfileScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val profile = vm.profile ?: return
    var showTermDialog by rememberSaveable { mutableStateOf(false) }
    var showLogoutDialog by rememberSaveable { mutableStateOf(false) }
    var showClearCacheDialog by rememberSaveable { mutableStateOf(false) }
    var showPrivacyDialog by rememberSaveable { mutableStateOf(false) }
    var showInfoDialog by rememberSaveable { mutableStateOf(false) }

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
                        Text(
                            profile.displayName.ifBlank { "未命名" },
                            fontSize = 20.sp,
                            fontWeight = FontWeight.W700,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        if (vm.isDemo) {
                            Spacer(Modifier.width(8.dp))
                            Badge("演示", MaterialTheme.colorScheme.tertiary)
                        }
                    }
                    Spacer(Modifier.height(4.dp))
                    Text(
                        if (vm.isDemo) "演示账号 · 不连接教务系统" else "学号 ${profile.xh}",
                        fontSize = 12.5.sp,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
                        maxLines = 1,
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
        }

        Spacer(Modifier.height(20.dp))
        ProfileSectionTitle("账号")
        CampusCard(padding = 0) {
            SettingRow(Icons.Outlined.Badge, "个人信息", "姓名、学号、学期与本地数据状态") {
                showInfoDialog = true
            }
        }

        Spacer(Modifier.height(20.dp))
        ProfileSectionTitle("教学设置")
        CampusCard(padding = 0) {
            SettingRow(
                Icons.Outlined.CalendarMonth,
                "开学第一周",
                vm.termStart.ifBlank { "未设置，将按校历自动推算" } + if (vm.termStart.isBlank()) "" else "（周一）",
            ) { showTermDialog = true }
            HorizontalDividerSoft()
            SettingRow(
                Icons.Outlined.CleaningServices,
                "清除本地数据",
                "清除加密保存的学号、姓名、自动登录会话与本地缓存",
            ) { showClearCacheDialog = true }
        }

        Spacer(Modifier.height(20.dp))
        ProfileSectionTitle("关于")
        CampusCard(padding = 0) {
            SettingRow(Icons.Outlined.PrivacyTip, "隐私说明", "查看数据与隐私说明") {
                showPrivacyDialog = true
            }
            HorizontalDividerSoft()
            SettingRow(
                Icons.Outlined.Info,
                "版本",
                AppViewModel.APP_VERSION,
                showChevron = false,
            ) {}
            HorizontalDividerSoft()
            SettingRow(
                Icons.Outlined.SystemUpdate,
                "检查更新",
                when {
                    vm.checkingUpdate -> "正在检查 GitHub 最新 Release…"
                    vm.updateMessage.isNotBlank() -> vm.updateMessage
                    else -> "自动检测 GitHub 最新 Release"
                },
            ) { if (!vm.checkingUpdate) vm.checkUpdate() }
        }

        Spacer(Modifier.height(24.dp))
        OutlinedButton(
            onClick = { showLogoutDialog = true },
            modifier = Modifier.fillMaxWidth().height(48.dp),
            shape = RoundedCornerShape(14.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.error.copy(alpha = 0.45f)),
            colors = ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error),
        ) {
            Icon(Icons.AutoMirrored.Outlined.Logout, null, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(8.dp))
            Text(if (vm.isDemo) "退出演示" else "退出登录", fontSize = 14.sp)
        }
        Spacer(Modifier.height(18.dp))
        Text(
            "烟理校园 · 烟台理工学院\n非官方学生工具",
            modifier = Modifier.fillMaxWidth(),
            fontSize = 11.5.sp,
            lineHeight = 18.sp,
            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.4f),
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(12.dp))
    }

    if (showTermDialog) {
        TermStartDialog(vm, onDismiss = { showTermDialog = false })
    }
    if (showInfoDialog) {
        PersonalInfoDialog(vm, onDismiss = { showInfoDialog = false })
    }
    if (showPrivacyDialog) {
        AlertDialog(
            onDismissRequest = { showPrivacyDialog = false },
            title = { Text("隐私说明") },
            text = {
                Text(
                    "1. 学号、密码只在本机使用，密码经教务系统公钥加密后提交，不保存明文。\n" +
                        "2. 登录会话、学号、姓名加密保存在系统安全存储中；退出登录或清除本地数据会删除会话。\n" +
                        "3. 课表、校历、成绩使用 AES-256-GCM 加密缓存在本机，只有点击刷新或切换学期时才重新拉取。\n" +
                        "4. 数据仅在本机展示，不上传任何第三方服务器。\n" +
                        "5. 本应用为非官方工具，请仅查询本人数据。",
                    fontSize = 12.5.sp,
                    lineHeight = 20.sp,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.62f),
                )
            },
            confirmButton = { TextButton(onClick = { showPrivacyDialog = false }) { Text("知道了") } },
        )
    }
    if (showClearCacheDialog) {
        AlertDialog(
            onDismissRequest = { showClearCacheDialog = false },
            title = { Text("清除本地数据") },
            text = { Text("将删除加密保存的学号姓名、自动登录会话和本地缓存，不影响教务系统里的任何数据。", fontSize = 13.sp) },
            confirmButton = {
                TextButton(onClick = { showClearCacheDialog = false; vm.clearCache() }) {
                    Text("清除", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { showClearCacheDialog = false }) { Text("取消") } },
        )
    }
    if (showLogoutDialog) {
        AlertDialog(
            onDismissRequest = { showLogoutDialog = false },
            title = { Text(if (vm.isDemo) "退出演示" else "退出登录") },
            text = { Text("将关闭当前会话并返回登录页。", fontSize = 13.sp) },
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
private fun ProfileSectionTitle(text: String) {
    Text(
        text,
        modifier = Modifier.padding(start = 4.dp, bottom = 8.dp),
        fontSize = 13.sp,
        fontWeight = FontWeight.W700,
        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
    )
}

@Composable
private fun SettingRow(
    icon: ImageVector,
    title: String,
    trailing: String,
    showChevron: Boolean = true,
    onClick: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(19.dp))
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurface)
            Spacer(Modifier.height(2.dp))
            Text(
                trailing,
                fontSize = 12.5.sp,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
        if (showChevron) {
            Spacer(Modifier.width(4.dp))
            Icon(
                Icons.Outlined.ChevronRight,
                null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f),
                modifier = Modifier.size(17.dp),
            )
        }
    }
}

@Composable
private fun HorizontalDividerSoft() {
    HorizontalDivider(
        modifier = Modifier.padding(start = 47.dp, end = 16.dp),
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f),
    )
}

@Composable
private fun PersonalInfoDialog(vm: AppViewModel, onDismiss: () -> Unit) {
    val profile = vm.profile
    val items = listOf(
        "姓名" to (profile?.displayName ?: ""),
        "学号" to (profile?.xh ?: ""),
        "学院" to (profile?.college ?: ""),
        "专业" to (profile?.major ?: ""),
        "班级" to (profile?.className ?: ""),
        "年级" to (profile?.gradeYear ?: ""),
        "入学日期" to (profile?.enrollmentDate ?: ""),
        "学籍状态" to (profile?.studentStatus ?: ""),
        "性别" to (profile?.gender ?: ""),
    ).filter { it.second.isNotBlank() }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("个人信息") },
        text = {
            Column(Modifier.heightIn(max = 420.dp).verticalScroll(rememberScrollState())) {
                items.forEach { (label, value) ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
                        Text(
                            label,
                            modifier = Modifier.width(76.dp),
                            fontSize = 12.sp,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
                        )
                        Text(
                            value,
                            modifier = Modifier.weight(1f),
                            fontSize = 13.sp,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("关闭") } },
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
        title = { Text("设置开学日期") },
        text = {
            Column {
                Text(
                    "用于计算当前教学周，支持 2026-08-31、2026/8/31、2026年8月31日",
                    fontSize = 13.sp,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f),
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
                    Text(error, fontSize = 12.sp, color = MaterialTheme.colorScheme.error)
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
