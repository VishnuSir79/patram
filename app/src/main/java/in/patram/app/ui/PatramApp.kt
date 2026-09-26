package `in`.patram.app.ui

import androidx.compose.runtime.Composable
import androidx.navigation.compose.rememberNavController
import `in`.patram.app.core.AppContainer
import `in`.patram.app.navigation.PatramNavHost

@Composable
fun PatramApp(container: AppContainer) {
    PatramNavHost(navController = rememberNavController(), container = container)
}
