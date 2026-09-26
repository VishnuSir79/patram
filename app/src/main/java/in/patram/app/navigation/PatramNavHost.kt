package `in`.patram.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.navArgument
import `in`.patram.app.core.AppContainer
import `in`.patram.app.documents.editor.DocumentEditorPlaceholderScreen
import `in`.patram.app.documents.viewer.PageViewerRoute
import `in`.patram.app.scanner.ScanRoute
import `in`.patram.app.scanner.ScanViewModel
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
    val scannerFactory = remember(container) {
        viewModelFactory {
            initializer {
                ScanViewModel(container.originalImageStore, container.scanSessionRepository, createSavedStateHandle())
            }
        }
    }

    NavHost(navController = navController, startDestination = AppDestination.Home.route) {
        composable(AppDestination.Home.route) {
            HomeRoute(
                viewModel = viewModel(factory = homeFactory),
                onScan = { navController.navigate("scanner?entry=camera") { launchSingleTop = true } },
                onImport = { navController.navigate("scanner?entry=gallery") { launchSingleTop = true } },
                onSettings = { navController.open(AppDestination.Settings) },
                onDocument = { pageId ->
                    navController.navigate("document/viewer?pageId=${android.net.Uri.encode(pageId)}") { launchSingleTop = true }
                },
            )
        }
        composable(
            AppDestination.Scanner.route,
            arguments = listOf(navArgument("entry") { type = NavType.StringType; defaultValue = "camera" }),
        ) {
            ScanRoute(viewModel = viewModel(factory = scannerFactory), onBack = { navController.popBackStack() })
        }
        composable(AppDestination.DocumentEditor.route) {
            DocumentEditorPlaceholderScreen(onBack = { navController.popBackStack() })
        }
        composable(
            AppDestination.DocumentViewer.route,
            arguments = listOf(navArgument("pageId") { type = NavType.StringType; nullable = true; defaultValue = null }),
        ) { entry ->
            PageViewerRoute(entry.arguments?.getString("pageId"), container.originalImageStore, onBack = { navController.popBackStack() })
        }
        composable(AppDestination.Settings.route) {
            SettingsScreen(onBack = { navController.popBackStack() })
        }
    }
}

private fun NavHostController.open(destination: AppDestination) {
    navigate(destination.route) { launchSingleTop = true }
}
