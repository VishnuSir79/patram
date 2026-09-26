package `in`.patram.app.scanner.camera

import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import java.io.File
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor
import kotlinx.coroutines.suspendCancellableCoroutine

/** CameraX owns its worker executors. Only callback delivery uses the shared IO dispatcher. */
internal suspend fun ImageCapture.captureTo(file: File) = suspendCancellableCoroutine { continuation ->
    try {
        takePicture(
            ImageCapture.OutputFileOptions.Builder(file).build(),
            Dispatchers.IO.asExecutor(),
            object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(result: ImageCapture.OutputFileResults) {
                    if (continuation.isActive) continuation.resume(Unit)
                    else file.delete() // A late callback may only remove its own unfinished capture.
                }

                override fun onError(exception: ImageCaptureException) {
                    file.delete()
                    if (continuation.isActive) continuation.resumeWithException(exception)
                }
            },
        )
    } catch (error: Exception) {
        if (continuation.isActive) continuation.resumeWithException(error)
    }
}
