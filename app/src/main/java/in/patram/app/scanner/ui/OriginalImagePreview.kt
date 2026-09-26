package `in`.patram.app.scanner.ui

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import `in`.patram.app.R
import `in`.patram.app.data.images.SampledImageDecoder
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private sealed interface ImagePreviewState {
    data object Loading : ImagePreviewState
    data object Failed : ImagePreviewState
    data class Ready(val bitmap: Bitmap) : ImagePreviewState
}

@Composable
internal fun OriginalImagePreview(path: String, modifier: Modifier = Modifier, onReady: (Boolean) -> Unit = {}) {
    var retry by remember(path) { mutableIntStateOf(0) }
    val result by produceState<ImagePreviewState>(ImagePreviewState.Loading, path, retry) {
        value = ImagePreviewState.Loading
        value = try {
            val bitmap = withContext(Dispatchers.IO) { SampledImageDecoder.decode(File(path)) }
            ImagePreviewState.Ready(bitmap)
        } catch (error: Exception) {
            if (error is CancellationException) throw error
            ImagePreviewState.Failed
        } catch (_: OutOfMemoryError) {
            ImagePreviewState.Failed
        }
    }
    LaunchedEffect(result) { onReady(result is ImagePreviewState.Ready) }
    Box(modifier, contentAlignment = Alignment.Center) {
        when (val state = result) {
            ImagePreviewState.Loading -> CircularProgressIndicator()
            ImagePreviewState.Failed -> ScannerMessage(
                stringResource(R.string.photo_preview_error_title),
                stringResource(R.string.photo_preview_error_message),
                stringResource(R.string.try_again),
                onAction = { retry++ },
            )
            is ImagePreviewState.Ready -> Image(
                bitmap = remember(state.bitmap) { state.bitmap.asImageBitmap() },
                contentDescription = stringResource(R.string.original_photo_description),
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Fit,
            )
        }
    }
    // Published bitmaps are released by GC once Compose/rendering drops them; never recycle a displayed bitmap.
}
