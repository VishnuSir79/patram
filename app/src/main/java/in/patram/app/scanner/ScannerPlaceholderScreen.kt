package `in`.patram.app.scanner

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import `in`.patram.app.R
import `in`.patram.app.ui.components.PlaceholderScreen

// FOUNDATION PLACEHOLDER: camera capture is intentionally not implemented.
@Composable
internal fun ScannerPlaceholderScreen(onBack: () -> Unit) {
    PlaceholderScreen(
        title = stringResource(R.string.scanner_title),
        description = stringResource(R.string.scanner_pending),
        icon = R.drawable.ic_scan,
        onBack = onBack,
    )
}
