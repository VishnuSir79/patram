package `in`.patram.app

import android.graphics.Bitmap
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
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.max
import org.opencv.android.Utils
import org.opencv.core.Core
import org.opencv.core.Mat
import org.opencv.core.Point
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

internal class OcrProcessor {
    private val documentPreprocessor = ScannerEnhancementEngineV3()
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
            val prepared = prepareFullResolutionBitmap(path, rotationDegrees)
            if (prepared == null) {
                finishFailure(requestId, recognition, IMAGE_UNAVAILABLE)
                return@execute
            }
            if (recognition.completed.get()) {
                prepared.bitmap.recycle()
                return@execute
            }
            processBitmap(requestId, recognition, prepared)
        }
    }

    private fun prepareFullResolutionBitmap(
        path: String,
        rotationDegrees: Int,
    ): PreparedBitmap? {
        DocumentVisionProcessor.ensureOpenCv()
        val preprocessingStarted = System.nanoTime()
        val source = Imgcodecs.imread(path, Imgcodecs.IMREAD_GRAYSCALE)
        if (source.empty()) return null
        val oriented = rotate(source, rotationDegrees)
        val deskewed = autoDeskew(oriented)
        val prepared = preprocessForRecognition(deskewed)
        return try {
            val bitmap = Bitmap.createBitmap(
                prepared.cols(),
                prepared.rows(),
                Bitmap.Config.ARGB_8888,
            )
            Utils.matToBitmap(prepared, bitmap)
            PreparedBitmap(
                bitmap = bitmap,
                preprocessingTimeMs = (System.nanoTime() - preprocessingStarted) /
                    NANOSECONDS_PER_MILLISECOND,
            )
        } finally {
            prepared.release()
            if (deskewed !== oriented) deskewed.release()
            if (oriented !== source) oriented.release()
            source.release()
        }
    }

    private fun preprocessForRecognition(source: Mat): Mat {
        return documentPreprocessor.renderOcrInput(source)
    }

    private fun autoDeskew(source: Mat): Mat {
        val analysis = boundedResize(source, DESKEW_ANALYSIS_MAXIMUM_DIMENSION)
        val edges = Mat()
        val lines = Mat()
        try {
            Imgproc.Canny(analysis, edges, 50.0, 150.0, 3, true)
            Imgproc.HoughLinesP(
                edges,
                lines,
                1.0,
                Math.PI / 180.0,
                DESKEW_HOUGH_THRESHOLD,
                analysis.cols() * MINIMUM_DESKEW_LINE_RATIO,
                MAXIMUM_DESKEW_LINE_GAP,
            )
            val angles = mutableListOf<Double>()
            for (row in 0 until lines.rows()) {
                val line = lines.get(row, 0) ?: continue
                if (line.size < 4) continue
                val length = hypot(line[2] - line[0], line[3] - line[1])
                if (length < analysis.cols() * MINIMUM_DESKEW_LINE_RATIO) continue
                val angle = Math.toDegrees(atan2(line[3] - line[1], line[2] - line[0]))
                if (abs(angle) <= MAXIMUM_AUTOMATIC_DESKEW_DEGREES) {
                    angles.add(angle)
                }
            }
            if (angles.size < MINIMUM_DESKEW_LINES) return source
            angles.sort()
            val median = angles[angles.size / 2]
            if (abs(median) < MINIMUM_AUTOMATIC_DESKEW_DEGREES) return source
            val transform = Imgproc.getRotationMatrix2D(
                Point(source.cols() / 2.0, source.rows() / 2.0),
                -median,
                1.0,
            )
            val output = Mat()
            return try {
                Imgproc.warpAffine(
                    source,
                    output,
                    transform,
                    source.size(),
                    Imgproc.INTER_CUBIC,
                    Core.BORDER_REPLICATE,
                    Scalar.all(255.0),
                )
                output
            } finally {
                transform.release()
            }
        } finally {
            lines.release()
            edges.release()
            if (analysis !== source) analysis.release()
        }
    }

    private fun boundedResize(source: Mat, maximumDimension: Int): Mat {
        val largest = max(source.cols(), source.rows())
        if (largest <= maximumDimension) return source
        val scale = maximumDimension.toDouble() / largest
        return Mat().also { output ->
            Imgproc.resize(
                source,
                output,
                Size(source.cols() * scale, source.rows() * scale),
                0.0,
                0.0,
                Imgproc.INTER_AREA,
            )
        }
    }

    private fun rotate(source: Mat, degrees: Int): Mat {
        val code = when (Math.floorMod(degrees, 360)) {
            90 -> Core.ROTATE_90_CLOCKWISE
            180 -> Core.ROTATE_180
            270 -> Core.ROTATE_90_COUNTERCLOCKWISE
            else -> return source
        }
        return Mat().also { output -> Core.rotate(source, output, code) }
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
        prepared: PreparedBitmap,
    ) {
        val bitmap = prepared.bitmap
        val recognitionStarted = System.nanoTime()
        try {
            val image = InputImage.fromBitmap(bitmap, 0)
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
                        finishSuccess(
                            requestId,
                            recognition,
                            HashMap(
                                selected.toChannel(bitmap.width, bitmap.height),
                            ).apply {
                                put(
                                    "diagnostics",
                                    mapOf(
                                        "preprocessingTimeMs" to
                                            prepared.preprocessingTimeMs,
                                        "recognitionTimeMs" to
                                            (System.nanoTime() - recognitionStarted) /
                                            NANOSECONDS_PER_MILLISECOND,
                                        "fullResolution" to true,
                                    ),
                                )
                            },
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
        val available = listOfNotNull(latin, devanagari)
            .filter { candidate -> candidate.filteredLines().isNotEmpty() }
        if (available.isEmpty()) return null
        val devanagariCandidate = available.firstOrNull {
            it.script == OcrScript.DEVANAGARI &&
                DEVANAGARI.containsMatchIn(it.filteredText())
        }
        val latinCandidate = available.firstOrNull { it.script == OcrScript.LATIN }
        if (
            devanagariCandidate != null &&
            (
                latinCandidate == null ||
                    devanagariCandidate.qualityScore() >=
                    latinCandidate.qualityScore() * DEVANAGARI_SELECTION_TOLERANCE
                )
        ) {
            return devanagariCandidate
        }
        return available.maxBy { candidate -> candidate.qualityScore() }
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

    private data class PreparedBitmap(
        val bitmap: Bitmap,
        val preprocessingTimeMs: Double,
    )

    private data class Candidate(
        val script: OcrScript,
        val text: Text,
    ) {
        fun filteredLines(): List<Text.Line> {
            val all = text.textBlocks.flatMap { block -> block.lines }
                .filter { line -> line.text.isNotBlank() }
            val filtered = all.filter { line ->
                line.confidence <= 0f || line.confidence >= MINIMUM_LINE_CONFIDENCE
            }
            return if (filtered.isEmpty()) all else filtered
        }

        fun filteredText(): String {
            val accepted = filteredLines().toSet()
            return text.textBlocks.mapNotNull { block ->
                val value = block.lines
                    .filter(accepted::contains)
                    .joinToString("\n") { line -> line.text.trimEnd() }
                    .trim()
                value.takeIf(String::isNotEmpty)
            }.joinToString("\n\n")
        }

        fun qualityScore(): Double {
            val lines = filteredLines()
            if (lines.isEmpty()) return 0.0
            val output = filteredText()
            val content = output.count(Char::isLetterOrDigit)
            if (content == 0) return 0.0
            val confidences = lines.mapNotNull { line ->
                line.confidence.takeIf { value -> value > 0f }?.toDouble()
            }
            val confidence = confidences.takeIf { values -> values.isNotEmpty() }
                ?.average() ?: UNKNOWN_CONFIDENCE_SCORE
            val matchingCharacters = when (script) {
                OcrScript.DEVANAGARI -> output.count { character ->
                    DEVANAGARI.matches(character.toString()) ||
                        character.isDigit()
                }
                OcrScript.LATIN -> output.count { character ->
                    character.isLetterOrDigit() &&
                        !DEVANAGARI.matches(character.toString())
                }
            }
            val scriptAffinity = matchingCharacters.toDouble() / content
            return (ln(content + 1.0) * 0.24) +
                (confidence * 0.46) +
                (scriptAffinity * 0.30)
        }

        fun toChannel(width: Int, height: Int): Map<String, Any?> {
            val lines = filteredLines()
            val confidences = lines.mapNotNull { line ->
                line.confidence.takeIf { value -> value > 0f }?.toDouble()
            }
            val languages = lines.mapNotNull { line ->
                line.recognizedLanguage.takeUnless { value ->
                    value.isBlank() || value == "und"
                }
            }.distinct()
            return mapOf(
                "text" to filteredText(),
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
        const val ENGINE_VERSION =
            "mlkit-text-recognition-v2-bundled-16.0.1-patram-sauvola-6"
        const val DESKEW_ANALYSIS_MAXIMUM_DIMENSION = 1600
        const val DESKEW_HOUGH_THRESHOLD = 52
        const val MINIMUM_DESKEW_LINE_RATIO = 0.16
        const val MAXIMUM_DESKEW_LINE_GAP = 18.0
        const val MINIMUM_DESKEW_LINES = 3
        const val MINIMUM_AUTOMATIC_DESKEW_DEGREES = 0.35
        const val MAXIMUM_AUTOMATIC_DESKEW_DEGREES = 9.0
        const val NANOSECONDS_PER_MILLISECOND = 1_000_000.0
        const val MINIMUM_LINE_CONFIDENCE = 0.12f
        const val UNKNOWN_CONFIDENCE_SCORE = 0.5
        const val DEVANAGARI_SELECTION_TOLERANCE = 0.82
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
