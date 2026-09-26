package `in`.patram.app.scanner

import `in`.patram.app.scanner.model.ScanPage

internal enum class ScanStage { RESTORING, CAMERA, PICKING, CAPTURING, IMPORTING, REVIEW, CONFIRMED, EXIT }
internal enum class IntakeFailure { CAPTURE, STORAGE, INVALID_IMAGE, IMAGE_TOO_LARGE, INTERRUPTED, PICKER_UNAVAILABLE }

internal data class ScanUiState(
    val stage: ScanStage = ScanStage.RESTORING,
    val page: ScanPage? = null,
    val working: Boolean = false,
    val launchPicker: Boolean = false,
    val error: IntakeFailure? = null,
)
