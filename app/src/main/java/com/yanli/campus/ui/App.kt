@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.yanli.campus.ui

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.yanli.campus.data.AppViewModel

@Composable
fun CampusApp(vm: AppViewModel) {
    val context = LocalContext.current
    LaunchedEffect(vm.toast) {
        if (vm.toast.isNotBlank()) {
            Toast.makeText(context, vm.toast, Toast.LENGTH_SHORT).show()
            vm.clearToast()
        }
    }
    val motion = MaterialTheme.motionScheme
    val spatial = motion.defaultSpatialSpec<Float>()
    val effects = motion.defaultEffectsSpec<Float>()
    Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
        AnimatedContent(
            targetState = vm.profile != null,
            modifier = Modifier.fillMaxSize(),
            transitionSpec = {
                (
                    fadeIn(animationSpec = effects) +
                        scaleIn(animationSpec = spatial, initialScale = 0.94f)
                    ) togetherWith (
                    fadeOut(animationSpec = effects) +
                        scaleOut(animationSpec = spatial, targetScale = 1.02f)
                    )
            },
            label = "auth-content",
        ) { loggedIn ->
            if (loggedIn) HomeScreen(vm) else LoginScreen(vm)
        }
    }
}
