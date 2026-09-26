package `in`.patram.app.documents.viewer

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import `in`.patram.app.R
import `in`.patram.app.ui.components.PlaceholderScreen

// FOUNDATION PLACEHOLDER: no file rendering or sharing exists yet.
@Composable
internal fun DocumentViewerPlaceholderScreen(onBack: () -> Unit) {
    PlaceholderScreen(
        title = stringResource(R.string.viewer_title),
        description = stringResource(R.string.viewer_pending),
        icon = R.drawable.ic_document,
        onBack = onBack,
    )
}
