package `in`.patram.app.documents.viewer

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import `in`.patram.app.R
import `in`.patram.app.data.images.OriginalImageStore
import `in`.patram.app.scanner.model.ScanPage
import `in`.patram.app.scanner.ui.PhotoReviewScreen
import `in`.patram.app.scanner.ui.ScannerMessage
import `in`.patram.app.scanner.ui.ScannerSystemBars
import `in`.patram.app.ui.theme.PatramTheme
import kotlinx.coroutines.CancellationException

private data class PageViewState(val loading: Boolean = true, val page: ScanPage? = null)

/** A single accepted original preview only; no document editor or export pipeline. */
@Composable
internal fun PageViewerRoute(pageId: String?, originals: OriginalImageStore, onBack: () -> Unit) {
    val state by produceState(PageViewState(), pageId) {
        value = try {
            PageViewState(false, pageId?.let { originals.read(it) }?.takeIf { it.accepted }?.page)
        } catch (error: Exception) {
            if (error is CancellationException) throw error
            PageViewState(false)
        }
    }
    PatramTheme(darkTheme = true) {
        ScannerSystemBars()
        val page = state.page
        if (page != null) {
            PhotoReviewScreen(page, accepted = true, busy = false, onBack = onBack, onRetake = {}, onUsePhoto = {}, onDone = onBack)
        } else {
            Surface(Modifier.fillMaxSize()) {
                Box(Modifier.fillMaxSize().safeDrawingPadding(), contentAlignment = Alignment.Center) {
                    if (state.loading) CircularProgressIndicator() else ScannerMessage(
                        stringResource(R.string.photo_preview_error_title),
                        stringResource(R.string.photo_record_unavailable),
                        stringResource(R.string.back_home), onAction = onBack,
                    )
                }
            }
        }
    }
}
