package com.yanli.campus

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.lifecycle.viewmodel.compose.viewModel
import com.yanli.campus.data.AppViewModel
import com.yanli.campus.ui.CampusApp
import com.yanli.campus.ui.YanliTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val vm: AppViewModel = viewModel()
            val mode = vm.themeMode
            YanliTheme(mode) {
                CampusApp(vm)
            }
        }
    }
}
