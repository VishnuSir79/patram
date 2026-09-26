package `in`.patram.app.scanner.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Button
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import `in`.patram.app.R
import `in`.patram.app.scanner.model.PageSource
import `in`.patram.app.scanner.model.ScanPage
import `in`.patram.app.ui.components.PatramIcon

@Composable
internal fun PhotoReviewScreen(
    page: ScanPage,
    accepted: Boolean,
    busy: Boolean,
    onBack: () -> Unit,
    onRetake: () -> Unit,
    onUsePhoto: () -> Unit,
    onDone: () -> Unit,
) {
    var imageReady by remember(page.pageId) { mutableStateOf(false) }
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(Modifier.fillMaxSize().safeDrawingPadding()) {
            Row(Modifier.fillMaxWidth().padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onBack, enabled = !busy) {
                    PatramIcon(R.drawable.ic_arrow_back, stringResource(R.string.navigate_back))
                }
                Text(stringResource(if (accepted) R.string.photo_kept_title else R.string.review_photo_title), style = MaterialTheme.typography.titleLarge)
            }
            Box(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 12.dp)) {
                OriginalImagePreview(page.originalImagePath, Modifier.fillMaxSize(), onReady = { imageReady = it })
            }
            Column(Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Text(
                    stringResource(if (accepted) R.string.photo_kept_message else R.string.review_photo_hint),
                    modifier = Modifier.fillMaxWidth(),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                )
                if (accepted) {
                    Button(onClick = onDone, modifier = Modifier.fillMaxWidth()) { Text(stringResource(R.string.done)) }
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        OutlinedButton(onClick = onRetake, enabled = !busy, modifier = Modifier.weight(1f)) {
                            Text(stringResource(if (page.source == PageSource.CAMERA) R.string.retake else R.string.choose_another_photo))
                        }
                        Button(onClick = onUsePhoto, enabled = imageReady && !busy, modifier = Modifier.weight(1f)) {
                            Text(stringResource(if (busy) R.string.saving_photo else R.string.use_photo))
                        }
                    }
                }
            }
        }
    }
}
