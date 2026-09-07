package `in`.patram.app

import java.io.File
import kotlin.math.max
import kotlin.system.measureNanoTime
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfInt
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

internal class DeveloperScannerLabProcessor(
    private val vision: DocumentVisionProcessor,
    private val enhancements: ImageEnhancementProcessor,
    private val exporter: ScannerDebugBundleExporter,
) {
    private var source: Mat? = null
    private val debugBitmaps = mutableMapOf<String, ByteArray>()

    fun loadSource(path: String): Map<String, Any> {
        DocumentVisionProcessor.ensureOpenCv()
        val file = File(path).canonicalFile
        require(file.isFile)
        val decoded = Imgcodecs.imread(file.path, Imgcodecs.IMREAD_COLOR)
        require(!decoded.empty())
        source?.release()
        source = decoded
        debugBitmaps.clear()
        debugBitmaps[ORIGINAL_FILE_NAME] = encode(
            decoded,
            ".jpg",
            DEBUG_JPEG_QUALITY,
        )
        val preview = boundedResize(decoded, PREVIEW_MAXIMUM_DIMENSION)
        return try {
            mapOf(
                "path" to file.path,
                "width" to decoded.cols(),
                "height" to decoded.rows(),
                "bytes" to encode(preview, ".jpg", PREVIEW_JPEG_QUALITY),
            )
        } finally {
            if (preview !== decoded) preview.release()
        }
    }

    fun analyzeGeometry(arguments: Map<String, Any?>): Map<String, Any> {
        val image = requireSource()
        val tuning = DocumentDetectionTuning(
            edgeThresholdScale = number(arguments, "edgeThreshold"),
            cornerConfidenceWeight = number(arguments, "cornerConfidence"),
            paperProbabilityWeight = number(arguments, "paperProbability"),
            aspectRatioWeight = number(arguments, "aspectRatioWeight"),
            textEvidenceWeight = number(arguments, "textEvidenceWeight"),
            backgroundPenaltyScale = number(arguments, "backgroundPenalty"),
        )
        lateinit var detection: Map<String, Any>
        val elapsed = measureNanoTime {
            detection = vision.detectCachedImage(image, tuning)
        }
        val result = HashMap<String, Any>(detection)
        cacheGeometryArtifacts(detection)
        val corners = detection["corners"] as? List<*>
        debugBitmaps.remove(PERSPECTIVE_FILE_NAME)
        if (corners != null && corners.size == 8) {
            try {
                val perspective = vision.renderCachedPerspective(
                    image,
                    corners.map { value -> (value as Number).toDouble() },
                    PREVIEW_MAXIMUM_DIMENSION,
                )
                result["perspectiveBytes"] = perspective.previewBytes
                debugBitmaps[PERSPECTIVE_FILE_NAME] = perspective.fullResolutionBytes
            } catch (_: Exception) {
                // Keep failure diagnostics exportable even when the warp is rejected.
                result["perspectiveConfidence"] = 0.0
                result["failureReasons"] =
                    ((result["failureReasons"] as? List<*>)?.filterIsInstance<String>()
                        ?: emptyList()) + "Perspective rejected"
            }
        }
        result["detectionTimeMs"] = elapsed / NANOSECONDS_PER_MILLISECOND
        return result
    }

    fun enhance(arguments: Map<String, Any?>): Map<String, Any> {
        val image = requireSource()
        val filter = EnhancementFilter.fromChannel(
            requireNotNull(arguments["filter"] as? String),
        )
        val recipe = EnhancementRecipe(
            adaptiveContrast = number(arguments, "adaptiveContrast"),
            adaptiveBrightness = number(arguments, "adaptiveBrightness"),
            shadowRemoval = number(arguments, "shadowRemoval"),
            highlightRecovery = number(arguments, "highlightRecovery"),
            noiseReduction = number(arguments, "noiseReduction"),
            backgroundWhitening = number(arguments, "backgroundWhitening"),
            sharpening = number(arguments, "sharpening"),
            colorSaturation = number(arguments, "colorSaturation"),
            deskewDegrees = number(arguments, "deskewDegrees"),
        )
        lateinit var rendered: Map<String, Any>
        val elapsed = measureNanoTime {
            rendered = enhancements.renderCachedPreview(
                image,
                filter,
                recipe,
                PREVIEW_MAXIMUM_DIMENSION,
                captureDebugOutput = true,
            )
        }
        val debugBytes = requireNotNull(rendered["debugBytes"] as? ByteArray)
        debugFileName(filter)?.let { name -> debugBitmaps[name] = debugBytes }
        return HashMap<String, Any>(rendered).apply {
            put("enhancementTimeMs", elapsed / NANOSECONDS_PER_MILLISECOND)
            if (filter == EnhancementFilter.ULTRA) {
                val ocrInput = enhancements.renderOcrInput(image)
                try {
                    put("ocrInputBytes", encode(ocrInput, ".png", null))
                } finally {
                    ocrInput.release()
                }
            }
        }
    }

    fun exportDebugBundle(arguments: Map<String, Any?>): String {
        requireSource()
        val folderName = requireNotNull(arguments["folderName"] as? String)
        val ocrText = requireNotNull(arguments["ocrText"] as? String)
        val diagnosticsJson = requireNotNull(arguments["diagnosticsJson"] as? String)
        val missing = REQUIRED_DEBUG_FILES.filterNot(debugBitmaps::containsKey)
        require(missing.isEmpty()) {
            "Scanner Lab has not produced: ${missing.joinToString()}"
        }
        return exporter.export(
            folderName = folderName,
            snapshot = ScannerDebugBundleSnapshot(
                bitmapFiles = debugBitmaps.toMap(),
                ocrText = ocrText,
                diagnosticsJson = diagnosticsJson,
            ),
        )
    }

    fun clear() {
        source?.release()
        source = null
        debugBitmaps.clear()
    }

    private fun cacheGeometryArtifacts(detection: Map<String, Any>) {
        cache(detection, "debugEdgeBytes", EDGE_FILE_NAME)
        cache(detection, "debugDocumentMaskBytes", DOCUMENT_MASK_FILE_NAME)
        cache(detection, "debugCandidateContoursBytes", CANDIDATE_CONTOURS_FILE_NAME)
        cache(detection, "debugWinningPolygonBytes", WINNING_POLYGON_FILE_NAME)
        cache(detection, "debugOverlayBytes", OVERLAY_FILE_NAME)
    }

    private fun cache(source: Map<String, Any>, key: String, fileName: String) {
        val bytes = requireNotNull(source[key] as? ByteArray) {
            "Scanner Lab did not return $key."
        }
        debugBitmaps[fileName] = bytes
    }

    private fun debugFileName(filter: EnhancementFilter): String? = when (filter) {
        EnhancementFilter.MAGIC_COLOR -> MAGIC_FILE_NAME
        EnhancementFilter.ULTRA -> ULTRA_FILE_NAME
        EnhancementFilter.BLACK_AND_WHITE -> WHITE_FILE_NAME
        EnhancementFilter.GRAYSCALE -> GRAYSCALE_FILE_NAME
        EnhancementFilter.PHOTO -> PHOTO_FILE_NAME
        else -> null
    }

    private fun requireSource(): Mat {
        return requireNotNull(source) { "A Scanner Lab source has not been loaded." }
    }

    private fun number(arguments: Map<String, Any?>, name: String): Double {
        return requireNotNull(arguments[name] as? Number).toDouble()
    }

    private fun boundedResize(image: Mat, maximumDimension: Int): Mat {
        val largest = max(image.cols(), image.rows())
        if (largest <= maximumDimension) return image
        val scale = maximumDimension.toDouble() / largest
        return Mat().also { output ->
            Imgproc.resize(
                image,
                output,
                Size(image.cols() * scale, image.rows() * scale),
                0.0,
                0.0,
                Imgproc.INTER_AREA,
            )
        }
    }

    private fun encode(image: Mat, extension: String, quality: Int?): ByteArray {
        val output = MatOfByte()
        val parameters = if (quality == null) {
            MatOfInt()
        } else {
            MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, quality)
        }
        return try {
            check(Imgcodecs.imencode(extension, image, output, parameters))
            output.toArray()
        } finally {
            parameters.release()
            output.release()
        }
    }

    private companion object {
        const val PREVIEW_MAXIMUM_DIMENSION = 1600
        const val PREVIEW_JPEG_QUALITY = 90
        const val DEBUG_JPEG_QUALITY = 95
        const val NANOSECONDS_PER_MILLISECOND = 1_000_000.0
        const val ORIGINAL_FILE_NAME = "original.jpg"
        const val EDGE_FILE_NAME = "edge.png"
        const val DOCUMENT_MASK_FILE_NAME = "document_mask.png"
        const val CANDIDATE_CONTOURS_FILE_NAME = "candidate_contours.png"
        const val WINNING_POLYGON_FILE_NAME = "winning_polygon.png"
        const val PERSPECTIVE_FILE_NAME = "perspective.jpg"
        const val WHITE_FILE_NAME = "white.jpg"
        const val MAGIC_FILE_NAME = "magic.jpg"
        const val ULTRA_FILE_NAME = "ultra.jpg"
        const val GRAYSCALE_FILE_NAME = "grayscale.jpg"
        const val PHOTO_FILE_NAME = "photo.jpg"
        const val OVERLAY_FILE_NAME = "overlay.jpg"
        val REQUIRED_DEBUG_FILES = setOf(
            ORIGINAL_FILE_NAME,
            EDGE_FILE_NAME,
            DOCUMENT_MASK_FILE_NAME,
            CANDIDATE_CONTOURS_FILE_NAME,
            WINNING_POLYGON_FILE_NAME,
            WHITE_FILE_NAME,
            MAGIC_FILE_NAME,
            ULTRA_FILE_NAME,
            GRAYSCALE_FILE_NAME,
            PHOTO_FILE_NAME,
            OVERLAY_FILE_NAME,
        )
    }
}
