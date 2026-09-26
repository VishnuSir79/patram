package `in`.patram.app.ui.home

import androidx.activity.compose.BackHandler
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.patram.app.R

@Composable
internal fun HomeRoute(
    viewModel: HomeViewModel,
    onScan: () -> Unit,
    onSettings: () -> Unit,
    onDocument: () -> Unit,
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var showImportNotice by rememberSaveable { mutableStateOf(false) }

    BackHandler(enabled = state.isSearchOpen) { viewModel.setSearchOpen(false) }

    HomeScreen(
        state = state,
        onScan = onScan,
        onImport = { showImportNotice = true },
        onSettings = onSettings,
        onDocument = onDocument,
        onSearchChange = viewModel::updateQuery,
        onSearchToggle = { viewModel.setSearchOpen(!state.isSearchOpen) },
    )

    if (showImportNotice) {
        AlertDialog(
            onDismissRequest = { showImportNotice = false },
            title = { Text(stringResource(R.string.import_gallery)) },
            text = { Text(stringResource(R.string.import_pending)) },
            confirmButton = {
                TextButton(onClick = { showImportNotice = false }) { Text(stringResource(R.string.understood)) }
            },
        )
    }
}
