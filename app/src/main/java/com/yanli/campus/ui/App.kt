package com.yanli.campus.ui

import android.widget.Toast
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
    Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
        if (vm.profile == null) LoginScreen(vm) else HomeScreen(vm)
    }
}
