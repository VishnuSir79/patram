package `in`.patram.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import `in`.patram.app.core.AppContainer
import `in`.patram.app.documents.editor.DocumentEditorPlaceholderScreen
import `in`.patram.app.documents.viewer.DocumentViewerPlaceholderScreen
import `in`.patram.app.scanner.ScannerPlaceholderScreen
import `in`.patram.app.ui.home.HomeRoute
import `in`.patram.app.ui.home.HomeViewModel
import `in`.patram.app.ui.settings.SettingsScreen

@Composable
internal fun PatramNavHost(navController: NavHostController, container: AppContainer) {
    val homeFactory = remember(container) {
        viewModelFactory {
            initializer {
                HomeViewModel(container.documentRepository, createSavedStateHandle())
            }
        }
    }

    NavHost(navController = navController, startDestination = AppDestination.Home.route) {
        composable(AppDestination.Home.route) {
            HomeRoute(
                viewModel = viewModel(factory = homeFactory),
                onScan = { navController.open(AppDestination.Scanner) },
                onSettings = { navController.open(AppDestination.Settings) },
                onDocument = { navController.open(AppDestination.DocumentViewer) },
            )
        }
        composable(AppDestination.Scanner.route) {
            ScannerPlaceholderScreen(onBack = { navController.popBackStack() })
        }
        composable(AppDestination.DocumentEditor.route) {
            DocumentEditorPlaceholderScreen(onBack = { navController.popBackStack() })
        }
        composable(AppDestination.DocumentViewer.route) {
            DocumentViewerPlaceholderScreen(onBack = { navController.popBackStack() })
        }
        composable(AppDestination.Settings.route) {
            SettingsScreen(onBack = { navController.popBackStack() })
        }
    }
}

private fun NavHostController.open(destination: AppDestination) {
    navigate(destination.route) { launchSingleTop = true }
}
