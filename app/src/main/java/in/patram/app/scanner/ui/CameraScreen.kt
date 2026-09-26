package `in`.patram.app.scanner.ui

import androidx.camera.core.ImageCapture
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import `in`.patram.app.R
import `in`.patram.app.scanner.camera.CameraFailure
import `in`.patram.app.scanner.camera.CameraPermissionGate
import `in`.patram.app.scanner.camera.CameraPreview
import `in`.patram.app.ui.components.PatramIcon

@Composable
internal fun CameraScreen(
    busy: Boolean,
    onBack: () -> Unit,
    onGallery: () -> Unit,
    onCapture: (ImageCapture) -> Unit,
) {
    var capture by remember { mutableStateOf<ImageCapture?>(null) }
    var hasFlash by remember { mutableStateOf(false) }
    var flash by rememberSaveable { mutableIntStateOf(ImageCapture.FLASH_MODE_OFF) }
    var retryKey by remember { mutableIntStateOf(0) }
    var cameraFailure by remember { mutableStateOf<CameraFailure?>(null) }
    val flashLabel = stringResource(when (flash) {
        ImageCapture.FLASH_MODE_ON -> R.string.flash_on
        ImageCapture.FLASH_MODE_AUTO -> R.string.flash_auto
        else -> R.string.flash_off
    })

    Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(Modifier.fillMaxSize().safeDrawingPadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onBack, enabled = !busy) {
                    PatramIcon(R.drawable.ic_arrow_back, stringResource(R.string.navigate_back))
                }
                Text(stringResource(R.string.scanner_title), Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                TextButton(
                    enabled = hasFlash && capture != null && !busy,
                    onClick = {
                        flash = when (flash) {
                            ImageCapture.FLASH_MODE_OFF -> ImageCapture.FLASH_MODE_ON
                            ImageCapture.FLASH_MODE_ON -> ImageCapture.FLASH_MODE_AUTO
                            else -> ImageCapture.FLASH_MODE_OFF
                        }
                    },
                ) { Text(if (hasFlash) flashLabel else stringResource(R.string.flash_unavailable)) }
            }
            Box(Modifier.weight(1f).fillMaxWidth().background(Color.Black), contentAlignment = Alignment.Center) {
                CameraPermissionGate(onGallery = onGallery) {
                    CameraPreview(
                        flashMode = if (hasFlash) flash else ImageCapture.FLASH_MODE_OFF,
                        retryKey = retryKey,
                        onReady = { useCase, available -> capture = useCase; hasFlash = available },
                        onFailure = { cameraFailure = it },
                        modifier = Modifier.fillMaxSize(),
                    )
                    if (cameraFailure != null) {
                        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                            Box(contentAlignment = Alignment.Center) {
                                ScannerMessage(
                                    title = stringResource(if (cameraFailure == CameraFailure.NO_CAMERA) R.string.no_camera_title else R.string.camera_error_title),
                                    message = stringResource(if (cameraFailure == CameraFailure.NO_CAMERA) R.string.no_camera_message else R.string.camera_error_message),
                                    action = stringResource(R.string.try_again),
                                    onAction = { cameraFailure = null; retryKey++ },
                                    secondary = stringResource(R.string.import_gallery),
                                    onSecondary = onGallery,
                                )
                            }
                        }
                    } else if (capture != null) {
                        DocumentFramingGuide(Modifier.fillMaxSize())
                    } else {
                        CircularProgressIndicator(Modifier.size(32.dp))
                    }
                }
            }
            Column(Modifier.fillMaxWidth().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(stringResource(if (busy) R.string.capturing_photo else R.string.camera_guide_hint), style = MaterialTheme.typography.bodyMedium)
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceEvenly) {
                    IconButton(onClick = onGallery, enabled = !busy, modifier = Modifier.size(56.dp)) {
                        PatramIcon(R.drawable.ic_gallery, stringResource(R.string.import_gallery), Modifier.size(28.dp))
                    }
                    ShutterButton(enabled = capture != null && cameraFailure == null && !busy, busy = busy) {
                        capture?.let(onCapture)
                    }
                    Box(Modifier.width(56.dp)) // Balance controls without suggesting unimplemented batch mode.
                }
            }
        }
    }
}

@Composable
private fun ShutterButton(enabled: Boolean, busy: Boolean, onClick: () -> Unit) {
    val label = stringResource(R.string.capture_photo)
    Box(
        modifier = Modifier.size(80.dp).border(2.dp, MaterialTheme.colorScheme.primary, CircleShape)
            .padding(7.dp).clip(CircleShape)
            .background(if (enabled) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceContainerHighest)
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) {
        if (busy) CircularProgressIndicator(Modifier.size(28.dp), strokeWidth = 2.dp)
        else CompositionLocalProvider(LocalContentColor provides if (enabled) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant) {
            PatramIcon(R.drawable.ic_scan, null, Modifier.size(30.dp))
        }
    }
}

/** Static corner marks only. They neither locate nor alter the captured document. */
@Composable
private fun DocumentFramingGuide(modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val guideWidth = minOf(size.width * 0.76f, size.height * 0.62f)
        val guideHeight = guideWidth * 1.35f
        val left = (size.width - guideWidth) / 2
        val top = (size.height - guideHeight) / 2
        val length = 24.dp.toPx()
        val stroke = 2.dp.toPx()
        listOf(Offset(left, top), Offset(left + guideWidth, top), Offset(left, top + guideHeight), Offset(left + guideWidth, top + guideHeight)).forEachIndexed { index, corner ->
            val dx = if (index % 2 == 0) length else -length
            val dy = if (index < 2) length else -length
            drawLine(Color.White.copy(alpha = 0.6f), corner, corner + Offset(dx, 0f), stroke)
            drawLine(Color.White.copy(alpha = 0.6f), corner, corner + Offset(0f, dy), stroke)
        }
    }
}
