package com.yanli.campus.ui

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.BorderStroke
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Bolt
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.HomeWork
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.WaterDrop
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.data.ElectricityBinding
import com.yanli.campus.data.ElectricityMeter
import com.yanli.campus.data.ElectricityRoom
import com.yanli.campus.data.ELECTRICITY_OFFICIAL

@Composable
fun ElectricityScreen(vm: AppViewModel, wide: Boolean, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    var showBind by remember { mutableStateOf(false) }
    val total = vm.meters.sumOf { it.balance }

    PageContainer(modifier = modifier, wide = wide) {
        PageHeader(
            title = "空调电费",
            subtitle = "宿舍水电余额与充值",
            loading = vm.electricityLoading,
            onRefresh = { vm.refreshElectricity() },
        )

        if (vm.binding == null) {
            CampusCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    IconBadge(Icons.Outlined.HomeWork, size = 40)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("尚未绑定宿舍", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                        Text("绑定后可查询空调电费、宿舍电费与余额", fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Button(
                        onClick = { showBind = true },
                        shape = MaterialTheme.shapes.small,
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 16.dp, vertical = 10.dp),
                    ) {
                        Text("绑定宿舍", style = MaterialTheme.typography.labelLarge)
                    }
                }
            }
        } else {
            BindingCard(vm.binding!!, onRebind = { vm.clearBinding(); showBind = true })
            if (vm.bindingInvalid) {
                Spacer(Modifier.height(10.dp))
                CampusCard {
                    Row(verticalAlignment = Alignment.Top) {
                        Icon(Icons.Outlined.ErrorOutline, null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(20.dp))
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("绑定已失效", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.error)
                            Spacer(Modifier.height(3.dp))
                            Text("房间令牌已过期，请重新绑定宿舍。", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Text("若连续失效，请先到官方缴费页确认该宿舍是否已开户，再重新绑定。", fontSize = 10.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        TextButton(onClick = { vm.clearBinding(); showBind = true }) { Text("重新绑定", fontSize = 11.sp) }
                    }
                }
            }
        }

        if (vm.binding != null) {
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                val amountColor = if (total > 0) MaterialTheme.colorScheme.onPrimaryContainer else MaterialTheme.colorScheme.error
                CampusCard(
                    Modifier.weight(1f),
                    containerColor = MaterialTheme.colorScheme.primaryContainer,
                    contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
                ) {
                    Text(
                        "当前余额",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.75f),
                    )
                    Spacer(Modifier.height(8.dp))
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text("¥", style = MaterialTheme.typography.titleSmall, color = amountColor)
                        Text(
                            formatMoney(total),
                            style = MaterialTheme.typography.headlineMedium,
                            fontWeight = FontWeight.Bold,
                            color = amountColor,
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                    Text(
                        if (vm.electricityLoading) "正在刷新…" else "共 ${vm.meters.size} 个表计",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.7f),
                    )
                }
                CampusCard(
                    Modifier.weight(1f),
                    containerColor = MaterialTheme.colorScheme.tertiaryContainer,
                    contentColor = MaterialTheme.colorScheme.onTertiaryContainer,
                ) {
                    Text(
                        "表计状态",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onTertiaryContainer.copy(alpha = 0.75f),
                    )
                    Spacer(Modifier.height(8.dp))
                    val normal = vm.meters.count { it.normal }
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(
                            "$normal",
                            style = MaterialTheme.typography.headlineMedium,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.onTertiaryContainer,
                        )
                        Text(
                            " / ${vm.meters.size}",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onTertiaryContainer.copy(alpha = 0.7f),
                            modifier = Modifier.padding(bottom = 4.dp),
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                    Text(
                        if (normal == vm.meters.size && vm.meters.isNotEmpty()) "全部正常" else "存在离线或欠费表计",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onTertiaryContainer.copy(alpha = 0.7f),
                    )
                }
            }
            Spacer(Modifier.height(14.dp))

            when {
                vm.electricityLoading && vm.meters.isEmpty() -> CampusCard { LoadingBlock("正在读取电费…") }
                vm.electricityError.isNotBlank() && vm.meters.isEmpty() -> CampusCard { ErrorBlock(vm.electricityError) { vm.refreshElectricity() } }
                vm.meters.isEmpty() -> CampusCard { EmptyBlock("该宿舍暂无表计数据") }
                else -> MeterGrid(vm.meters, wide) { meter ->
                    val url = "$ELECTRICITY_OFFICIAL?roomNo=${Uri.encode(meter.roomNo)}&meterId=${Uri.encode(meter.meterId)}"
                    runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                }
            }

            Spacer(Modifier.height(2.dp))
            CampusCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    IconBadge(Icons.AutoMirrored.Outlined.OpenInNew, size = 34)
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text("充值说明", fontSize = 12.sp, fontWeight = FontWeight.Medium)
                        Spacer(Modifier.height(3.dp))
                        Text(
                            "充值以元为单位，支付接口按分提交。到账可能有 5-15 分钟延迟，请支付完成后返回本页刷新。微信支付需在微信内打开官方缴费页。",
                            fontSize = 10.sp,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            lineHeight = 15.sp,
                        )
                    }
                }
                Spacer(Modifier.height(8.dp))
                FilledTonalButton(
                    onClick = {
                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ELECTRICITY_OFFICIAL))) }
                    },
                    shape = MaterialTheme.shapes.small,
                    modifier = Modifier.align(Alignment.End),
                ) { Text("打开官方缴费页", style = MaterialTheme.typography.labelMedium) }
            }
        }

        Spacer(Modifier.height(16.dp))
    }

    if (showBind) {
        BindDialog(vm, onDismiss = { showBind = false })
    }
}

@Composable
private fun BindingCard(binding: ElectricityBinding, onRebind: () -> Unit) {
    CampusCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconBadge(Icons.Outlined.Bolt, size = 40)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(binding.roomNo, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(3.dp))
                Text(
                    binding.projectName.ifBlank { "已绑定宿舍" },
                    fontSize = 10.5.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            TextButton(onClick = onRebind) { Text("更换宿舍", fontSize = 11.sp) }
        }
    }
}

@Composable
private fun MeterGrid(meters: List<ElectricityMeter>, wide: Boolean, onRecharge: (ElectricityMeter) -> Unit) {
    if (!wide) {
        meters.forEach { meter ->
            MeterCard(meter) { onRecharge(meter) }
            Spacer(Modifier.height(12.dp))
        }
    } else {
        meters.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                row.forEach { meter ->
                    Box(Modifier.weight(1f)) { MeterCard(meter) { onRecharge(meter) } }
                }
                if (row.size == 1) Spacer(Modifier.weight(1f))
            }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun MeterCard(meter: ElectricityMeter, onRecharge: () -> Unit) {
    CampusCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(
                if (meter.isWater) Icons.Outlined.WaterDrop else Icons.Outlined.Bolt,
                null,
                tint = if (meter.isWater) MaterialTheme.colorScheme.tertiary else MaterialTheme.colorScheme.primary,
                modifier = Modifier.size(19.dp),
            )
            Spacer(Modifier.width(8.dp))
            Text(meter.title, style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
            Badge(
                meter.statusLabel,
                if (meter.normal) MaterialTheme.colorScheme.tertiary else MaterialTheme.colorScheme.error,
            )
        }
        Spacer(Modifier.height(12.dp))
        Row(verticalAlignment = Alignment.Bottom) {
            Text("¥", style = MaterialTheme.typography.titleSmall, color = if (meter.balance > 0) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.error)
            Text(
                formatMoney(meter.balance),
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
                color = if (meter.balance > 0) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.error,
            )
            Spacer(Modifier.weight(1f))
            FilledTonalButton(
                onClick = onRecharge,
                shape = MaterialTheme.shapes.small,
                contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 16.dp, vertical = 9.dp),
            ) {
                Icon(Icons.Outlined.Bolt, null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(4.dp))
                Text("充值", style = MaterialTheme.typography.labelMedium)
            }
        }
        Spacer(Modifier.height(8.dp))
        Row {
            Text("${meter.circuitSummary} · 今日 ${formatMoney(meter.dayUse)} ${meter.unit}", fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Spacer(Modifier.weight(1f))
            if (meter.meterSn.isNotBlank()) Text("表号 ${meter.meterSn}", fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun BindDialog(vm: AppViewModel, onDismiss: () -> Unit) {
    var roomNo by remember { mutableStateOf(vm.binding?.roomNo ?: "") }
    var selectedProject by remember { mutableStateOf(vm.projects.firstOrNull()?.id.orEmpty()) }
    var selectedRoom by remember { mutableStateOf<ElectricityRoom?>(null) }
    LaunchedEffect(Unit) { vm.loadProjects() }
    LaunchedEffect(vm.projects) {
        if (selectedProject.isBlank()) selectedProject = vm.projects.firstOrNull()?.id.orEmpty()
    }
    LaunchedEffect(vm.binding?.roomId) {
        if (vm.binding != null) onDismiss()
    }

    Dialog(onDismissRequest = { if (!vm.bindingInProgress) onDismiss() }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(
            modifier = Modifier.fillMaxWidth(0.92f).heightIn(max = 680.dp),
            shape = MaterialTheme.shapes.extraLarge,
            color = MaterialTheme.colorScheme.surfaceContainerHigh,
        ) {
            Column(Modifier.padding(20.dp).verticalScroll(rememberScrollState())) {
                Text("绑定宿舍", style = MaterialTheme.typography.titleLarge)
                Spacer(Modifier.height(4.dp))
                Text("选择校区项目并搜索房间号，绑定后才能查询电费", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.height(16.dp))

                Text("项目 / 校区", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.height(6.dp))
                if (vm.projects.isEmpty()) {
                    Text("正在加载项目…", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        vm.projects.forEach { project ->
                            val selected = project.id == selectedProject
                            Row(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                                    .background(
                                        if (selected) MaterialTheme.colorScheme.secondaryContainer
                                        else MaterialTheme.colorScheme.surfaceContainerHighest,
                                    )
                                    .clickable { selectedProject = project.id; selectedRoom = null; vm.searchRooms(project.id, roomNo) }
                                    .padding(horizontal = 12.dp, vertical = 9.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(project.name, fontSize = 12.sp, color = if (selected) MaterialTheme.colorScheme.onSecondaryContainer else MaterialTheme.colorScheme.onSurface, modifier = Modifier.weight(1f))
                                if (selected) Icon(Icons.Outlined.CheckCircle, null, tint = MaterialTheme.colorScheme.onSecondaryContainer, modifier = Modifier.size(17.dp))
                            }
                        }
                    }
                }

                Spacer(Modifier.height(14.dp))
                Text("房间号", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(Modifier.height(6.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = roomNo,
                        onValueChange = { roomNo = it; selectedRoom = null },
                        modifier = Modifier.weight(1f),
                        placeholder = { Text("如 4#南-1-127", fontSize = 12.sp) },
                        singleLine = true,
                        shape = MaterialTheme.shapes.small,
                        textStyle = MaterialTheme.typography.bodyMedium,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Text),
                    )
                    Spacer(Modifier.width(8.dp))
                    Button(
                        onClick = { vm.searchRooms(selectedProject, roomNo) },
                        enabled = roomNo.isNotBlank() && selectedProject.isNotBlank() && !vm.roomSearching,
                        shape = RoundedCornerShape(12.dp),
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                    ) {
                        if (vm.roomSearching) CircularProgressIndicator(Modifier.size(15.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.onPrimary)
                        else Icon(Icons.Outlined.Search, null, modifier = Modifier.size(17.dp))
                    }
                }

                if (vm.bindError.isNotBlank()) {
                    Spacer(Modifier.height(10.dp))
                    Text(
                        vm.bindError,
                        fontSize = 10.5.sp,
                        color = MaterialTheme.colorScheme.onErrorContainer,
                        modifier = Modifier.fillMaxWidth().clip(MaterialTheme.shapes.small)
                            .background(MaterialTheme.colorScheme.errorContainer).padding(9.dp),
                    )
                }

                if (vm.rooms.isNotEmpty()) {
                    Spacer(Modifier.height(12.dp))
                    Text("搜索结果", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Spacer(Modifier.height(6.dp))
                    Column(Modifier.fillMaxWidth().heightIn(max = 190.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        vm.rooms.forEach { room ->
                            val selected = selectedRoom?.id == room.id
                            Row(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                                    .background(
                                        if (selected) MaterialTheme.colorScheme.secondaryContainer
                                        else MaterialTheme.colorScheme.surfaceContainerHighest,
                                    )
                                    .clickable { selectedRoom = room }
                                    .padding(horizontal = 12.dp, vertical = 9.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(Modifier.weight(1f)) {
                                    Text(room.locationName, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                                    if (room.projectName.isNotBlank()) {
                                        Text(room.projectName, fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                }
                                if (selected) Icon(Icons.Outlined.CheckCircle, null, tint = MaterialTheme.colorScheme.onSecondaryContainer, modifier = Modifier.size(18.dp))
                            }
                        }
                    }
                }

                Spacer(Modifier.height(18.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(
                        onClick = onDismiss,
                        modifier = Modifier.weight(1f).height(44.dp),
                        shape = MaterialTheme.shapes.small,
                        enabled = !vm.bindingInProgress,
                    ) { Text("取消", fontSize = 13.sp) }
                    Button(
                        onClick = { selectedRoom?.let { vm.bindRoom(it) } },
                        modifier = Modifier.weight(1f).height(44.dp),
                        shape = MaterialTheme.shapes.small,
                        enabled = selectedRoom != null && !vm.bindingInProgress,
                    ) {
                        if (vm.bindingInProgress) {
                            CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp, color = MaterialTheme.colorScheme.onPrimary)
                            Spacer(Modifier.width(8.dp))
                            Text("绑定中…", fontSize = 13.sp)
                        } else Text("确认绑定", fontSize = 13.sp)
                    }
                }
                Spacer(Modifier.height(4.dp))
                val context = LocalContext.current
                TextButton(
                    onClick = {
                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ELECTRICITY_OFFICIAL))) }
                    },
                    modifier = Modifier.align(Alignment.CenterHorizontally),
                ) {
                    Text("找不到宿舍？请先在官方缴费页确认房间号", fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}
