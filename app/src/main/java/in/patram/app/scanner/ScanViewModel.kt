package `in`.patram.app.scanner

import android.net.Uri
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import `in`.patram.app.data.images.ImageTooLargeException
import `in`.patram.app.data.images.InvalidImageException
import `in`.patram.app.data.images.OriginalImageStore
import `in`.patram.app.scanner.model.PageSource
import java.io.File
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

/** Owns page intake, not a Camera, PreviewView or Activity. All file work lives in the store. */
internal class ScanViewModel(
    private val originals: OriginalImageStore,
    private val session: ScanSessionRepository,
    private val savedState: SavedStateHandle,
) : ViewModel() {
    private val fromGallery = savedState.get<String>("entry") == "gallery"
    private val mutableState = MutableStateFlow(ScanUiState())
    val uiState = mutableState.asStateFlow()

    init {
        viewModelScope.launch {
            val id = savedState.get<String>(PAGE_ID)
            val previous = savedState.get<String>(STAGE)
            try {
                val stored = id?.let { originals.read(it) }
                // A restored Activity Result can arrive while the disk read is suspended.
                if (uiState.value.stage != ScanStage.RESTORING) return@launch
                if (stored != null) {
                    publish(ScanUiState(if (stored.accepted) ScanStage.CONFIRMED else ScanStage.REVIEW, page = stored.page))
                } else if (previous in listOf(ScanStage.CAPTURING.name, ScanStage.IMPORTING.name, ScanStage.REVIEW.name)) {
                    if (id != null) originals.deletePending(id)
                    publish(ScanUiState(fallbackStage(), error = IntakeFailure.INTERRUPTED))
                } else if (previous == ScanStage.PICKING.name) {
                    publish(ScanUiState(ScanStage.PICKING, launchPicker = savedState[PICKER_PENDING] ?: false))
                } else if (fromGallery) {
                    requestGallery()
                } else {
                    publish(ScanUiState(ScanStage.CAMERA))
                }
            } catch (error: Exception) {
                if (error is CancellationException) throw error
                if (uiState.value.stage == ScanStage.RESTORING) {
                    publish(ScanUiState(fallbackStage(), error = IntakeFailure.STORAGE))
                }
            }
        }
    }

    fun capture(takePicture: suspend (File) -> Unit) {
        if (uiState.value.stage != ScanStage.CAMERA || uiState.value.working) return
        val id = newPageId()
        publish(ScanUiState(ScanStage.CAPTURING, working = true))
        viewModelScope.launch {
            try {
                val output = originals.captureFile(id)
                takePicture(output)
                val page = originals.finishCapture(id, System.currentTimeMillis())
                publish(ScanUiState(ScanStage.REVIEW, page))
            } catch (error: Exception) {
                runCatching { originals.deletePending(id) }
                if (error is CancellationException) throw error
                publish(ScanUiState(ScanStage.CAMERA, error = failure(error)))
            }
        }
    }

    fun requestGallery() {
        if (uiState.value.working) return
        savedState[PICKER_PENDING] = true
        publish(ScanUiState(ScanStage.PICKING, launchPicker = true))
    }

    fun pickerLaunched() {
        savedState[PICKER_PENDING] = false
        mutableState.value = uiState.value.copy(launchPicker = false)
    }

    fun pickerUnavailable() {
        publish(ScanUiState(fallbackStage(), error = IntakeFailure.PICKER_UNAVAILABLE))
    }

    fun gallerySelected(uri: Uri?) {
        if (uiState.value.working) return
        if (uri == null) {
            publish(ScanUiState(if (fromGallery) ScanStage.EXIT else ScanStage.CAMERA))
            return
        }
        val id = newPageId()
        publish(ScanUiState(ScanStage.IMPORTING, working = true))
        viewModelScope.launch {
            try {
                val page = originals.importImage(id, uri, System.currentTimeMillis())
                publish(ScanUiState(ScanStage.REVIEW, page))
            } catch (error: Exception) {
                runCatching { originals.deletePending(id) }
                if (error is CancellationException) throw error
                publish(ScanUiState(fallbackStage(), error = failure(error)))
            }
        }
    }

    fun acceptPhoto() {
        val current = uiState.value
        val page = current.page ?: return
        if (current.stage != ScanStage.REVIEW || current.working) return
        mutableState.value = current.copy(working = true, error = null)
        viewModelScope.launch {
            try {
                val accepted = session.accept(page)
                publish(ScanUiState(ScanStage.CONFIRMED, accepted))
            } catch (error: Exception) {
                if (error is CancellationException) throw error
                mutableState.value = current.copy(error = IntakeFailure.STORAGE)
            }
        }
    }

    fun discardPhoto(retake: Boolean) {
        val current = uiState.value
        val page = current.page ?: return
        if (current.stage != ScanStage.REVIEW || current.working) return
        mutableState.value = current.copy(working = true, error = null)
        viewModelScope.launch {
            try {
                originals.discard(page.pageId)
                savedState.remove<String>(PAGE_ID)
                publish(ScanUiState(ScanStage.CAMERA))
                when {
                    retake && page.source == PageSource.GALLERY -> requestGallery()
                    !retake && fromGallery -> publish(ScanUiState(ScanStage.EXIT))
                }
            } catch (error: Exception) {
                if (error is CancellationException) throw error
                mutableState.value = current.copy(error = IntakeFailure.STORAGE)
            }
        }
    }

    fun dismissError() { mutableState.value = uiState.value.copy(error = null) }

    private fun newPageId(): String = UUID.randomUUID().toString().also { savedState[PAGE_ID] = it }
    private fun fallbackStage() = if (fromGallery) ScanStage.PICKING else ScanStage.CAMERA
    private fun publish(state: ScanUiState) {
        savedState[STAGE] = state.stage.name
        mutableState.value = state
    }

    private fun failure(error: Exception): IntakeFailure = when (error) {
        is InvalidImageException -> IntakeFailure.INVALID_IMAGE
        is ImageTooLargeException -> IntakeFailure.IMAGE_TOO_LARGE
        is ImageCaptureException -> if (error.imageCaptureError == ImageCapture.ERROR_FILE_IO) IntakeFailure.STORAGE else IntakeFailure.CAPTURE
        else -> IntakeFailure.STORAGE
    }

    private companion object {
        const val PAGE_ID = "scan.pageId"
        const val STAGE = "scan.stage"
        const val PICKER_PENDING = "scan.pickerPending"
    }
}
