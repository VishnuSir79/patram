package `in`.patram.app.scanner.camera

import android.annotation.SuppressLint
import android.view.OrientationEventListener
import android.view.Surface
import androidx.camera.core.CameraSelector
import androidx.camera.core.CameraState
import androidx.camera.core.ImageCapture
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Observer
import androidx.lifecycle.compose.LocalLifecycleOwner

internal enum class CameraFailure { NO_CAMERA, BINDING }

/** Binds only Preview + ImageCapture. No analysis frames or fake edge detection. */
@SuppressLint("MissingPermission") // Composed only inside CameraPermissionGate; binding exceptions are handled below.
@Composable
internal fun CameraPreview(
    flashMode: Int,
    retryKey: Int,
    onReady: (ImageCapture?, Boolean) -> Unit,
    onFailure: (CameraFailure) -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val owner = LocalLifecycleOwner.current
    val ready by rememberUpdatedState(onReady)
    val failure by rememberUpdatedState(onFailure)
    val previewView = remember(context) {
        PreviewView(context).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FIT_CENTER // Preserve the sensor aspect ratio, including letterboxing.
        }
    }
    val imageCapture = remember(retryKey) {
        ImageCapture.Builder()
            .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
            .setJpegQuality(95)
            .setResolutionSelector(
                ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .setResolutionStrategy(ResolutionStrategy.HIGHEST_AVAILABLE_STRATEGY)
                    .build(),
            ).build()
    }
    androidx.compose.runtime.SideEffect { imageCapture.flashMode = flashMode }

    AndroidView(factory = { previewView }, modifier = modifier)

    DisposableEffect(previewView, owner, imageCapture) {
        var disposed = false
        var provider: ProcessCameraProvider? = null
        var cameraInfo: androidx.camera.core.CameraInfo? = null
        var stateObserver: Observer<CameraState>? = null
        var streamObserver: Observer<PreviewView.StreamState>? = null
        val preview = Preview.Builder().setResolutionSelector(
            ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY).build(),
        ).build()
        imageCapture.targetRotation = previewView.display?.rotation ?: Surface.ROTATION_0
        val orientation = object : OrientationEventListener(context.applicationContext) {
            override fun onOrientationChanged(degrees: Int) {
                if (degrees == ORIENTATION_UNKNOWN) return
                imageCapture.targetRotation = when (degrees) {
                    in 45..134 -> Surface.ROTATION_270
                    in 135..224 -> Surface.ROTATION_180
                    in 225..314 -> Surface.ROTATION_90
                    else -> Surface.ROTATION_0
                }
            }
        }
        val future = ProcessCameraProvider.getInstance(context.applicationContext)
        future.addListener({
            if (!disposed) {
                try {
                    val cameraProvider = future.get() // Listener runs only once this future is complete.
                    provider = cameraProvider
                    if (!cameraProvider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                        failure(CameraFailure.NO_CAMERA)
                    } else {
                        preview.setSurfaceProvider(previewView.surfaceProvider)
                        val camera = cameraProvider.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, preview, imageCapture)
                        cameraInfo = camera.cameraInfo
                        val hasFlash = camera.cameraInfo.hasFlashUnit()
                        if (!hasFlash) imageCapture.flashMode = ImageCapture.FLASH_MODE_OFF
                        streamObserver = Observer<PreviewView.StreamState> { state ->
                            ready(if (state == PreviewView.StreamState.STREAMING) imageCapture else null, hasFlash)
                        }.also { previewView.previewStreamState.observe(owner, it) }
                        stateObserver = Observer<CameraState> { state ->
                            if (state.error != null) {
                                ready(null, hasFlash)
                                failure(CameraFailure.BINDING)
                            }
                        }.also { camera.cameraInfo.cameraState.observe(owner, it) }
                        if (orientation.canDetectOrientation()) orientation.enable()
                    }
                } catch (_: Exception) {
                    ready(null, false)
                    failure(CameraFailure.BINDING)
                }
            }
        }, ContextCompat.getMainExecutor(context))

        onDispose {
            disposed = true
            orientation.disable()
            streamObserver?.let { previewView.previewStreamState.removeObserver(it) }
            stateObserver?.let { cameraInfo?.cameraState?.removeObserver(it) }
            provider?.unbind(preview, imageCapture) // Never unbind another screen's use cases.
            ready(null, false)
        }
    }
}
