package `in`.patram.app.ui.home

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle

@Composable
internal fun HomeRoute(
    viewModel: HomeViewModel,
    onScan: () -> Unit,
    onImport: () -> Unit,
    onSettings: () -> Unit,
    onDocument: (String) -> Unit,
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

    BackHandler(enabled = state.isSearchOpen) { viewModel.setSearchOpen(false) }

    HomeScreen(
        state = state,
        onScan = onScan,
        onImport = onImport,
        onSettings = onSettings,
        onDocument = onDocument,
        onSearchChange = viewModel::updateQuery,
        onSearchToggle = { viewModel.setSearchOpen(!state.isSearchOpen) },
    )
}
