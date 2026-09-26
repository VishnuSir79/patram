package `in`.patram.app.documents.editor

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import `in`.patram.app.R
import `in`.patram.app.ui.components.PlaceholderScreen

// FOUNDATION PLACEHOLDER: no editable document or image pipeline exists yet.
@Composable
internal fun DocumentEditorPlaceholderScreen(onBack: () -> Unit) {
    PlaceholderScreen(
        title = stringResource(R.string.editor_title),
        description = stringResource(R.string.editor_pending),
        icon = R.drawable.ic_document,
        onBack = onBack,
    )
}
