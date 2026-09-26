package `in`.patram.app.scanner.camera

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import `in`.patram.app.R
import `in`.patram.app.scanner.ui.ScannerMessage
import `in`.patram.app.scanner.ui.findActivity

@Composable
internal fun CameraPermissionGate(onGallery: () -> Unit, content: @Composable () -> Unit) {
    val context = LocalContext.current
    val activity = context.findActivity()
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val preferences = remember(context) { context.applicationContext.getSharedPreferences("camera-permission", 0) }
    fun granted() = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
    fun permanent() = preferences.getBoolean("requested", false) &&
        activity != null && !ActivityCompat.shouldShowRequestPermissionRationale(activity, Manifest.permission.CAMERA)

    var hasPermission by remember { mutableStateOf(granted()) }
    var deniedPermanently by remember { mutableStateOf(!hasPermission && permanent()) }
    var requesting by rememberSaveable { mutableStateOf(false) }
    var settingsFailed by remember { mutableStateOf(false) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { allowed ->
        requesting = false
        hasPermission = allowed
        deniedPermanently = !allowed && permanent()
    }
    val request = {
        if (!requesting) {
            preferences.edit().putBoolean("requested", true).apply()
            requesting = true
            launcher.launch(Manifest.permission.CAMERA)
        }
    }

    DisposableEffect(lifecycle, activity) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                requesting = false
                hasPermission = granted()
                deniedPermanently = !hasPermission && permanent()
            }
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer) }
    }
    LaunchedEffect(Unit) {
        if (!hasPermission && !preferences.getBoolean("requested", false)) request()
    }

    if (hasPermission) content() else {
        ScannerMessage(
            title = stringResource(R.string.camera_permission_title),
            message = stringResource(
                when {
                    settingsFailed -> R.string.camera_settings_failed
                    deniedPermanently -> R.string.camera_permission_settings
                    else -> R.string.camera_permission_explanation
                },
            ),
            action = stringResource(if (deniedPermanently) R.string.open_settings else R.string.allow_camera),
            onAction = {
                if (deniedPermanently) {
                    try {
                        context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}")))
                    } catch (_: Exception) { settingsFailed = true }
                } else request()
            },
            secondary = stringResource(R.string.import_gallery),
            onSecondary = onGallery,
        )
    }
}
