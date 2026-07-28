package `in`.patram.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

internal class OcrProcessor {
    private val latinRecognizer: TextRecognizer = TextRecognition.getClient(
        TextRecognizerOptions.DEFAULT_OPTIONS,
    )
    private val devanagariRecognizer: TextRecognizer = TextRecognition.getClient(
        DevanagariTextRecognizerOptions.Builder().build(),
    )
    private val decodeExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val pending = ConcurrentHashMap<String, PendingRecognition>()

    fun recognizePage(
        requestId: String,
        path: String,
        rotationDegrees: Int,
        onSuccess: (Map<String, Any?>) -> Unit,
        onFailure: (String) -> Unit,
    ) {
        if (
            requestId.isBlank() ||
            path.isBlank() ||
            rotationDegrees !in setOf(0, 90, 180, 270)
        ) {
            onFailure(INVALID_ARGUMENTS)
            return
        }
        val recognition = PendingRecognition(onSuccess, onFailure)
        if (pending.putIfAbsent(requestId, recognition) != null) {
            onFailure(INVALID_ARGUMENTS)
            return
        }
        decodeExecutor.execute {
            val bitmap = decodeBoundedBitmap(path)
            if (bitmap == null) {
                finishFailure(requestId, recognition, IMAGE_UNAVAILABLE)
                return@execute
            }
            if (recognition.completed.get()) {
                bitmap.recycle()
                return@execute
            }
            processBitmap(requestId, recognition, bitmap, rotationDegrees)
        }
    }

    private fun decodeBoundedBitmap(path: String): Bitmap? {
        val bounds = BitmapFactory.Options().apply {
            inJustDecodeBounds = true
        }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            return null
        }
        var sampleSize = 1
        while (
            maxOf(bounds.outWidth, bounds.outHeight) / sampleSize >
            OCR_MAXIMUM_SOURCE_DIMENSION
        ) {
            sampleSize *= 2
        }
        return BitmapFactory.decodeFile(
            path,
            BitmapFactory.Options().apply {
                inSampleSize = sampleSize
            },
        )
    }

    fun cancel(requestId: String): Boolean {
        val recognition = pending.remove(requestId) ?: return false
        if (recognition.completed.compareAndSet(false, true)) {
            recognition.onFailure(CANCELLED)
            return true
        }
        return false
    }

    fun close() {
        pending.entries.toList().forEach { (requestId, recognition) ->
            finishFailure(requestId, recognition, CANCELLED)
        }
        decodeExecutor.shutdownNow()
        latinRecognizer.close()
        devanagariRecognizer.close()
    }

    private fun processBitmap(
        requestId: String,
        recognition: PendingRecognition,
        bitmap: Bitmap,
        rotationDegrees: Int,
    ) {
        try {
            val image = InputImage.fromBitmap(bitmap, rotationDegrees)
            val latinTask = latinRecognizer.process(image)
            val devanagariTask = devanagariRecognizer.process(image)
            Tasks.whenAllComplete(latinTask, devanagariTask).addOnCompleteListener {
                try {
                    val latin = if (latinTask.isSuccessful) {
                        Candidate(OcrScript.LATIN, requireNotNull(latinTask.result))
                    } else {
                        null
                    }
                    val devanagari = if (devanagariTask.isSuccessful) {
                        Candidate(
                            OcrScript.DEVANAGARI,
                            requireNotNull(devanagariTask.result),
                        )
                    } else {
                        null
                    }
                    val selected = selectCandidate(latin, devanagari)
                    if (selected == null) {
                        finishFailure(requestId, recognition, RECOGNITION_FAILED)
                    } else {
                        val width = if (rotationDegrees % 180 == 0) {
                            bitmap.width
                        } else {
                            bitmap.height
                        }
                        val height = if (rotationDegrees % 180 == 0) {
                            bitmap.height
                        } else {
                            bitmap.width
                        }
                        finishSuccess(
                            requestId,
                            recognition,
                            selected.toChannel(width, height),
                        )
                    }
                } catch (_: Exception) {
                    finishFailure(requestId, recognition, RECOGNITION_FAILED)
                } finally {
                    bitmap.recycle()
                }
            }
        } catch (_: Exception) {
            bitmap.recycle()
            finishFailure(requestId, recognition, RECOGNITION_FAILED)
        }
    }

    private fun selectCandidate(
        latin: Candidate?,
        devanagari: Candidate?,
    ): Candidate? {
        if (devanagari != null && DEVANAGARI.containsMatchIn(devanagari.text.text)) {
            return devanagari
        }
        if (latin != null && latin.text.text.isNotBlank()) {
            return latin
        }
        return devanagari ?: latin
    }

    private fun finishSuccess(
        requestId: String,
        recognition: PendingRecognition,
        output: Map<String, Any?>,
    ) {
        pending.remove(requestId, recognition)
        if (recognition.completed.compareAndSet(false, true)) {
            recognition.onSuccess(output)
        }
    }

    private fun finishFailure(
        requestId: String,
        recognition: PendingRecognition,
        code: String,
    ) {
        pending.remove(requestId, recognition)
        if (recognition.completed.compareAndSet(false, true)) {
            recognition.onFailure(code)
        }
    }

    private data class PendingRecognition(
        val onSuccess: (Map<String, Any?>) -> Unit,
        val onFailure: (String) -> Unit,
        val completed: AtomicBoolean = AtomicBoolean(false),
    )

    private data class Candidate(
        val script: OcrScript,
        val text: Text,
    ) {
        fun toChannel(width: Int, height: Int): Map<String, Any?> {
            val lines = text.textBlocks.flatMap { block -> block.lines }
            val confidences = lines.mapNotNull { line ->
                line.confidence.takeIf { value -> value > 0f }?.toDouble()
            }
            val languages = lines.mapNotNull { line ->
                line.recognizedLanguage.takeUnless { value ->
                    value.isBlank() || value == "und"
                }
            }.distinct()
            return mapOf(
                "text" to text.text,
                "script" to script.channelValue,
                "confidence" to confidences.takeIf { it.isNotEmpty() }?.average(),
                "engineVersion" to ENGINE_VERSION,
                "languages" to languages,
                "lines" to lines.map { line -> line.toChannel(width, height) },
            )
        }
    }

    private enum class OcrScript(val channelValue: String) {
        LATIN("latin"),
        DEVANAGARI("devanagari"),
    }

    private companion object {
        const val ENGINE_VERSION = "mlkit-text-recognition-v2-bundled-16.0.1"
        const val OCR_MAXIMUM_SOURCE_DIMENSION = 4096
        const val INVALID_ARGUMENTS = "ocr_invalid_arguments"
        const val IMAGE_UNAVAILABLE = "ocr_image_unavailable"
        const val RECOGNITION_FAILED = "ocr_recognition_failed"
        const val CANCELLED = "ocr_cancelled"
        val DEVANAGARI = Regex("[\\u0900-\\u097F]")
    }
}

private fun Text.Line.toChannel(width: Int, height: Int): Map<String, Any?> {
    val bounds = boundingBox?.let { rectangle ->
        val safeWidth = width.coerceAtLeast(1).toDouble()
        val safeHeight = height.coerceAtLeast(1).toDouble()
        mapOf(
            "left" to (rectangle.left / safeWidth).coerceIn(0.0, 1.0),
            "top" to (rectangle.top / safeHeight).coerceIn(0.0, 1.0),
            "right" to (rectangle.right / safeWidth).coerceIn(0.0, 1.0),
            "bottom" to (rectangle.bottom / safeHeight).coerceIn(0.0, 1.0),
        )
    }
    return mapOf(
        "text" to text,
        "bounds" to bounds,
        "confidence" to confidence.takeIf { it > 0f }?.toDouble(),
        "languageTag" to recognizedLanguage.takeUnless {
            it.isBlank() || it == "und"
        },
    )
}
