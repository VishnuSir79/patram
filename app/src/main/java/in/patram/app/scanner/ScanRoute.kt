package `in`.patram.app.scanner

import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import `in`.patram.app.R
import `in`.patram.app.scanner.camera.captureTo
import `in`.patram.app.scanner.ui.CameraScreen
import `in`.patram.app.scanner.ui.PhotoReviewScreen
import `in`.patram.app.scanner.ui.ScannerMessage
import `in`.patram.app.scanner.ui.ScannerSystemBars
import `in`.patram.app.ui.theme.PatramTheme

@Composable
internal fun ScanRoute(viewModel: ScanViewModel, onBack: () -> Unit) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    var confirmDiscard by rememberSaveable { mutableStateOf(false) }
    // Registered for this whole destination, including restoration while the picker is open.
    val picker = rememberLauncherForActivityResult(PickVisualMedia(), viewModel::gallerySelected)
    LaunchedEffect(state.launchPicker) {
        if (state.launchPicker) {
            viewModel.pickerLaunched()
            try {
                picker.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly))
            } catch (_: Exception) { viewModel.pickerUnavailable() }
        }
    }
    LaunchedEffect(state.stage) { if (state.stage == ScanStage.EXIT) onBack() }
    val back = {
        if (!state.working) {
            if (state.stage == ScanStage.REVIEW) confirmDiscard = true else onBack()
        }
    }
    BackHandler { back() }

    PatramTheme(darkTheme = true) {
        ScannerSystemBars()
        when (state.stage) {
            ScanStage.CAMERA, ScanStage.CAPTURING -> CameraScreen(
                busy = state.working,
                onBack = back,
                onGallery = viewModel::requestGallery,
                onCapture = { capture -> viewModel.capture { file -> capture.captureTo(file) } },
            )
            ScanStage.REVIEW, ScanStage.CONFIRMED -> state.page?.let { page ->
                PhotoReviewScreen(
                    page, state.stage == ScanStage.CONFIRMED, state.working,
                    onBack = back,
                    onRetake = { viewModel.discardPhoto(retake = true) },
                    onUsePhoto = viewModel::acceptPhoto,
                    onDone = onBack,
                )
            }
            ScanStage.PICKING -> Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                Box(Modifier.fillMaxSize().safeDrawingPadding(), contentAlignment = Alignment.Center) {
                    ScannerMessage(
                        stringResource(R.string.import_gallery),
                        stringResource(R.string.gallery_picker_hint),
                        stringResource(R.string.choose_photo),
                        onAction = viewModel::requestGallery,
                        secondary = stringResource(R.string.navigate_back),
                        onSecondary = onBack,
                    )
                }
            }
            else -> Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                Box(Modifier.fillMaxSize().safeDrawingPadding(), contentAlignment = Alignment.Center) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        CircularProgressIndicator()
                        if (state.stage == ScanStage.IMPORTING) Text(stringResource(R.string.importing_photo))
                    }
                }
            }
        }
        if (confirmDiscard) {
            AlertDialog(
                onDismissRequest = { confirmDiscard = false },
                title = { Text(stringResource(R.string.discard_photo_title)) },
                text = { Text(stringResource(R.string.discard_photo_message)) },
                confirmButton = {
                    TextButton(onClick = { confirmDiscard = false; viewModel.discardPhoto(retake = false) }) {
                        Text(stringResource(R.string.discard_photo))
                    }
                },
                dismissButton = {
                    TextButton(onClick = { confirmDiscard = false }) { Text(stringResource(R.string.keep_reviewing)) }
                },
            )
        }
        state.error?.let { error ->
            AlertDialog(
                onDismissRequest = viewModel::dismissError,
                title = { Text(stringResource(R.string.photo_action_error)) },
                text = { Text(stringResource(error.messageResource())) },
                confirmButton = {
                    TextButton(onClick = viewModel::dismissError) { Text(stringResource(R.string.understood)) }
                },
            )
        }
    }
}

private fun IntakeFailure.messageResource(): Int = when (this) {
    IntakeFailure.CAPTURE -> R.string.capture_error_message
    IntakeFailure.STORAGE -> R.string.storage_error_message
    IntakeFailure.INVALID_IMAGE -> R.string.invalid_image_message
    IntakeFailure.IMAGE_TOO_LARGE -> R.string.image_too_large_message
    IntakeFailure.INTERRUPTED -> R.string.intake_interrupted_message
    IntakeFailure.PICKER_UNAVAILABLE -> R.string.picker_unavailable_message
}
