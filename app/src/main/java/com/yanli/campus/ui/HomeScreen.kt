package com.yanli.campus.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.selection.selectable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.BarChart
import androidx.compose.material.icons.outlined.Bolt
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.automirrored.outlined.EventNote
import androidx.compose.material.icons.outlined.PersonOutline
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.VerticalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.R
import com.yanli.campus.data.AppViewModel

private data class NavItem(val label: String, val icon: ImageVector)

private val navItems = listOf(
    NavItem("课表", Icons.Outlined.CalendarMonth),
    NavItem("校历", Icons.AutoMirrored.Outlined.EventNote),
    NavItem("成绩", Icons.Outlined.BarChart),
    NavItem("电费", Icons.Outlined.Bolt),
    NavItem("我的", Icons.Outlined.PersonOutline),
)

@Composable
fun HomeScreen(vm: AppViewModel) {
    BoxWithConstraints(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
        val wide = maxWidth >= 900.dp
        LaunchedEffect(vm.tab, vm.profile) {
            if (vm.profile?.demo == true) return@LaunchedEffect
            when (vm.tab) {
                0 -> if (vm.schedule == null) vm.refreshSchedule()
                1 -> if (vm.calendar == null) vm.refreshCalendar()
                2 -> {
                    if (vm.grades == null) vm.refreshGrades()
                    if (vm.plan == null) vm.refreshPlan()
                }
            }
        }
        if (wide) {
            Row(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
                SideRail(vm)
                VerticalDivider(color = MaterialTheme.colorScheme.outline.copy(alpha = 0.7f))
                Box(Modifier.weight(1f).fillMaxHeight()) {
                    ScreenHost(vm, wide = true)
                }
            }
        } else {
            Scaffold(
                containerColor = MaterialTheme.colorScheme.background,
                bottomBar = {
                    NavigationBar(containerColor = MaterialTheme.colorScheme.surface, tonalElevation = 0.dp) {
                        navItems.forEachIndexed { index, item ->
                            NavigationBarItem(
                                selected = vm.tab == index,
                                onClick = { vm.tab = index },
                                icon = { Icon(item.icon, item.label, modifier = Modifier.size(21.dp)) },
                                label = { Text(item.label, fontSize = 10.5.sp) },
                                colors = NavigationBarItemDefaults.colors(
                                    selectedIconColor = SeedBlue,
                                    selectedTextColor = SeedBlue,
                                    indicatorColor = SeedBlue.copy(alpha = 0.10f),
                                    unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant,
                                    unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant,
                                ),
                            )
                        }
                    }
                },
            ) { padding ->
                Box(Modifier.fillMaxSize().padding(padding)) {
                    ScreenHost(vm, wide = false)
                }
            }
        }
    }
}

@Composable
private fun SideRail(vm: AppViewModel) {
    Column(
        Modifier.width(96.dp).fillMaxHeight().background(MaterialTheme.colorScheme.surface)
            .padding(vertical = 18.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Image(
            painter = painterResource(R.drawable.app_icon),
            contentDescription = null,
            modifier = Modifier.size(46.dp).clip(RoundedCornerShape(13.dp)),
            contentScale = ContentScale.Crop,
        )
        Spacer(Modifier.height(6.dp))
        Text("烟理校园", fontSize = 10.5.sp, fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurface)
        Spacer(Modifier.height(22.dp))
        navItems.forEachIndexed { index, item ->
            val selected = vm.tab == index
            Column(
                Modifier.fillMaxWidth().padding(horizontal = 10.dp).clip(RoundedCornerShape(14.dp))
                    .background(if (selected) SeedBlue.copy(alpha = 0.10f) else Color.Transparent)
                    .selectable(selected) { vm.tab = index }
                    .padding(vertical = 10.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Icon(
                    item.icon, item.label,
                    tint = if (selected) SeedBlue else MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(22.dp),
                )
                Spacer(Modifier.height(4.dp))
                Text(
                    item.label, fontSize = 11.sp,
                    color = if (selected) SeedBlue else MaterialTheme.colorScheme.onSurfaceVariant,
                    fontWeight = if (selected) FontWeight.Medium else FontWeight.Normal,
                )
            }
            Spacer(Modifier.height(6.dp))
        }
        Spacer(Modifier.weight(1f))
        Text("v${AppViewModel.APP_VERSION}", fontSize = 9.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f))
    }
}

@Composable
private fun ScreenHost(vm: AppViewModel, wide: Boolean) {
    val modifier = Modifier.fillMaxSize()
    when (vm.tab) {
        0 -> ScheduleScreen(vm, wide, modifier)
        1 -> CalendarScreen(vm, wide, modifier)
        2 -> GradesScreen(vm, wide, modifier)
        3 -> ElectricityScreen(vm, wide, modifier)
        else -> ProfileScreen(vm, wide, modifier)
    }
}
