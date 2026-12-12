@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.yanli.campus.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.outlined.BarChart
import androidx.compose.material.icons.outlined.Bolt
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.GridView
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.NavigationRailItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.VerticalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yanli.campus.R
import com.yanli.campus.data.AppViewModel

private data class NavItem(val label: String, val icon: ImageVector, val selectedIcon: ImageVector)

private val navItems = listOf(
    NavItem("课表", Icons.Outlined.GridView, Icons.Filled.GridView),
    NavItem("校历", Icons.Outlined.CalendarMonth, Icons.Filled.CalendarMonth),
    NavItem("成绩", Icons.Outlined.BarChart, Icons.Filled.BarChart),
    NavItem("电费", Icons.Outlined.Bolt, Icons.Filled.Bolt),
    NavItem("我的", Icons.Outlined.Person, Icons.Filled.Person),
)

@Composable
fun HomeScreen(vm: AppViewModel) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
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
            Row(Modifier.fillMaxSize()) {
                SideRail(vm)
                VerticalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                Box(Modifier.weight(1f).fillMaxHeight().windowInsetsPadding(WindowInsets.safeDrawing)) {
                    ScreenHost(vm, wide = true)
                }
            }
        } else {
            Scaffold(
                containerColor = MaterialTheme.colorScheme.background,
                bottomBar = {
                    NavigationBar(
                        containerColor = MaterialTheme.colorScheme.surfaceContainerLowest,
                        tonalElevation = 0.dp,
                    ) {
                        navItems.forEachIndexed { index, item ->
                            NavigationBarItem(
                                selected = vm.tab == index,
                                onClick = { vm.tab = index },
                                icon = { Icon(if (vm.tab == index) item.selectedIcon else item.icon, item.label, modifier = Modifier.size(22.dp)) },
                                label = {
                                    Text(
                                        item.label,
                                        style = MaterialTheme.typography.labelMedium,
                                        textAlign = TextAlign.Center,
                                    )
                                },
                                colors = NavigationBarItemDefaults.colors(
                                    selectedIconColor = MaterialTheme.colorScheme.primary,
                                    selectedTextColor = MaterialTheme.colorScheme.onSurface,
                                    indicatorColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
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
    Surface(color = MaterialTheme.colorScheme.surface, modifier = Modifier.fillMaxHeight()) {
        Column(
            Modifier.fillMaxHeight()
                .windowInsetsPadding(
                    WindowInsets.safeDrawing.only(
                        WindowInsetsSides.Top + WindowInsetsSides.Bottom + WindowInsetsSides.Start,
                    ),
                )
                .width(190.dp)
                .padding(vertical = 18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Image(
                painter = painterResource(R.drawable.app_icon),
                contentDescription = null,
                modifier = Modifier.size(48.dp).clip(RoundedCornerShape(12.dp)),
                contentScale = ContentScale.Crop,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                "烟理校园",
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.W700,
                color = MaterialTheme.colorScheme.onSurface,
            )
            Spacer(Modifier.height(16.dp))
            Column(
                Modifier.weight(1f).fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Top,
            ) {
                navItems.forEachIndexed { index, item ->
                    val selected = vm.tab == index
                    NavigationRailItem(
                        selected = selected,
                        onClick = { vm.tab = index },
                        icon = { Icon(if (selected) item.selectedIcon else item.icon, item.label, modifier = Modifier.size(22.dp)) },
                        label = { Text(item.label, style = MaterialTheme.typography.labelMedium) },
                        alwaysShowLabel = true,
                        colors = NavigationRailItemDefaults.colors(
                            selectedIconColor = MaterialTheme.colorScheme.primary,
                            selectedTextColor = MaterialTheme.colorScheme.onSurface,
                            indicatorColor = MaterialTheme.colorScheme.secondaryContainer,
                            unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant,
                            unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant,
                        ),
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
                    )
                }
            }
            Spacer(Modifier.height(8.dp))
            Text(
                "v${AppViewModel.APP_VERSION}",
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
            )
        }
    }
}

@Composable
private fun ScreenHost(vm: AppViewModel, wide: Boolean) {
    val modifier = Modifier.fillMaxSize()
    val motion = MaterialTheme.motionScheme
    val spatialX = motion.defaultSpatialSpec<IntOffset>()
    val spatialScale = motion.defaultSpatialSpec<Float>()
    val effects = motion.defaultEffectsSpec<Float>()
    AnimatedContent(
        targetState = vm.tab,
        modifier = modifier,
        transitionSpec = {
            val forward = targetState > initialState
            val enter = if (forward) 1 else -1
            (
                slideInHorizontally(animationSpec = spatialX) { width -> width / 14 * enter } +
                    fadeIn(animationSpec = effects) +
                    scaleIn(animationSpec = spatialScale, initialScale = 0.97f)
                ) togetherWith (
                slideOutHorizontally(animationSpec = spatialX) { width -> -width / 20 * enter } +
                    fadeOut(animationSpec = effects) +
                    scaleOut(animationSpec = spatialScale, targetScale = 0.99f)
                )
        },
        label = "tab-content",
    ) { tab ->
        when (tab) {
            0 -> ScheduleScreen(vm, wide, modifier)
            1 -> CalendarScreen(vm, wide, modifier)
            2 -> GradesScreen(vm, wide, modifier)
            3 -> ElectricityScreen(vm, wide, modifier)
            else -> ProfileScreen(vm, wide, modifier)
        }
    }
}