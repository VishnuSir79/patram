package `in`.patram.app

import java.io.File
import java.util.Collections
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.max
import org.opencv.core.Core
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfInt
import org.opencv.core.Point
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

internal data class EnhancementRecipe(
    val adaptiveContrast: Double,
    val adaptiveBrightness: Double,
    val shadowRemoval: Double,
    val highlightRecovery: Double,
    val noiseReduction: Double,
    val backgroundWhitening: Double,
    val sharpening: Double,
    val colorSaturation: Double,
    val deskewDegrees: Double,
) {
    init {
        require(adaptiveContrast in 0.0..1.0)
        require(adaptiveBrightness in 0.0..1.0)
        require(shadowRemoval in 0.0..1.0)
        require(highlightRecovery in 0.0..1.0)
        require(noiseReduction in 0.0..1.0)
        require(backgroundWhitening in 0.0..1.0)
        require(sharpening in 0.0..1.0)
        require(colorSaturation in 0.0..1.0)
        require(deskewDegrees in -15.0..15.0)
    }
}

internal enum class EnhancementFilter(val channelValue: String) {
    ORIGINAL("original"),
    AUTO("auto"),
    MAGIC_COLOR("magicColor"),
    COLOR("color"),
    BLACK_AND_WHITE("blackAndWhite"),
    GRAYSCALE("grayscale"),
    PHOTO("photo"),
    ULTRA("ultra");

    companion object {
        fun fromChannel(value: String): EnhancementFilter = when (value) {
            "original" -> ORIGINAL
            "auto" -> AUTO
            "magicColor" -> MAGIC_COLOR
            "color" -> COLOR
            "blackAndWhite" -> BLACK_AND_WHITE
            "grayscale" -> GRAYSCALE
            "photo" -> PHOTO
            "ultra" -> ULTRA
            else -> throw IllegalArgumentException("Unknown enhancement filter.")
        }
    }
}

/**
 * Stable method-channel facade for Scanner Engine V3.
 * Preview and export invoke the same full-resolution renderer; preview is only
 * downsampled after rendering for transport to Flutter.
 */
internal class ImageEnhancementProcessor(cacheDirectory: File) {
    private val engine = ScannerEnhancementEngineV3()
    private val outputDirectory = File(cacheDirectory, "enhancements").also { directory ->
        check(directory.exists() || directory.mkdirs())
    }
    private val outputSequence = AtomicInteger()
    private val uncommittedOutputs = Collections.synchronizedSet(mutableSetOf<String>())

    fun renderPreview(
        path: String,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
        maximumDimension: Int,
    ): Map<String, Any> {
        DocumentVisionProcessor.ensureOpenCv()
        val source = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!source.empty())
        return try {
            renderCachedPreview(source, filter, recipe, maximumDimension)
        } finally {
            source.release()
        }
    }

    internal fun renderCachedPreview(
        source: Mat,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
        maximumDimension: Int,
        captureDebugOutput: Boolean = false,
    ): Map<String, Any> {
        require(!source.empty())
        require(maximumDimension in MINIMUM_PREVIEW_DIMENSION..MAXIMUM_PREVIEW_DIMENSION)
        val oriented = applyDeskew(source, recipe.deskewDegrees)
        val processed = engine.render(oriented, filter, recipe)
        val bounded = boundedResize(processed.image, maximumDimension)
        val encoded = MatOfByte()
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, PREVIEW_JPEG_QUALITY)
        return try {
            check(Imgcodecs.imencode(".jpg", bounded, encoded, parameters))
            HashMap<String, Any>().apply {
                put("bytes", encoded.toArray())
                put("pipeline", processed.pipelineId)
                put("hardwareAccelerated", false)
                if (captureDebugOutput) {
                    put("debugBytes", encodeOutput(processed.image, filter))
                }
            }
        } finally {
            parameters.release()
            encoded.release()
            if (bounded !== processed.image) bounded.release()
            processed.image.release()
            if (oriented !== source) oriented.release()
        }
    }

    private fun encodeOutput(image: Mat, filter: EnhancementFilter): ByteArray {
        val encoded = MatOfByte()
        val parameters = outputEncodingParameters(filter)
        return try {
            check(Imgcodecs.imencode(".jpg", image, encoded, parameters))
            encoded.toArray()
        } finally {
            parameters.release()
            encoded.release()
        }
    }

    fun renderOutput(
        path: String,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
    ): Map<String, Any> {
        DocumentVisionProcessor.ensureOpenCv()
        val source = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!source.empty())
        val oriented = applyDeskew(source, recipe.deskewDegrees)
        val processingStarted = System.nanoTime()
        val processed = engine.render(oriented, filter, recipe)
        val processingTimeMs = (System.nanoTime() - processingStarted) /
            NANOSECONDS_PER_MILLISECOND
        val parameters = outputEncodingParameters(filter)
        val output = File(
            outputDirectory,
            "patram-enhanced-${System.currentTimeMillis()}-${outputSequence.incrementAndGet()}.jpg",
        )
        return try {
            check(!output.exists())
            check(Imgcodecs.imwrite(output.path, processed.image, parameters))
            uncommittedOutputs.add(output.canonicalPath)
            mapOf(
                "path" to output.path,
                "width" to processed.image.cols(),
                "height" to processed.image.rows(),
                "pipeline" to processed.pipelineId,
                "hardwareAccelerated" to false,
                "diagnostics" to mapOf(
                    "sourceWidth" to source.cols(),
                    "sourceHeight" to source.rows(),
                    "outputWidth" to processed.image.cols(),
                    "outputHeight" to processed.image.rows(),
                    "processingTimeMs" to processingTimeMs,
                    "fullResolution" to true,
                    "previewAndExportPipelineUnified" to true,
                    "engine" to ENGINE_VERSION,
                ),
            )
        } finally {
            parameters.release()
            processed.image.release()
            if (oriented !== source) oriented.release()
            source.release()
        }
    }

    internal fun diagnostics(
        source: Mat,
        magicRecipe: EnhancementRecipe,
        ultraRecipe: EnhancementRecipe,
    ): V3EnhancementDiagnostics {
        require(!source.empty())
        return engine.diagnostics(source, magicRecipe, ultraRecipe)
    }

    internal fun renderOcrInput(source: Mat): Mat {
        require(!source.empty())
        return engine.renderOcrInput(source)
    }

    fun discardOutput(path: String): Boolean {
        val output = File(path).canonicalFile
        if (output.parentFile != outputDirectory.canonicalFile ||
            !uncommittedOutputs.remove(output.path)
        ) {
            return false
        }
        return !output.exists() || output.delete()
    }

    fun commitOutput(path: String): Boolean {
        val output = File(path).canonicalFile
        if (output.parentFile != outputDirectory.canonicalFile || !output.exists()) {
            return false
        }
        return uncommittedOutputs.remove(output.path)
    }

    fun close() {
        synchronized(uncommittedOutputs) {
            uncommittedOutputs.forEach { path ->
                val output = File(path)
                if (output.parentFile == outputDirectory && output.isFile) {
                    output.delete()
                }
            }
            uncommittedOutputs.clear()
        }
    }

    private fun applyDeskew(source: Mat, degrees: Double): Mat {
        if (abs(degrees) <= MINIMUM_DESKEW_DEGREES) return source
        val transform = Imgproc.getRotationMatrix2D(
            Point(source.cols() / 2.0, source.rows() / 2.0),
            degrees,
            1.0,
        )
        val result = Mat()
        return try {
            Imgproc.warpAffine(
                source,
                result,
                transform,
                source.size(),
                Imgproc.INTER_CUBIC,
                Core.BORDER_REPLICATE,
                Scalar.all(255.0),
            )
            result
        } finally {
            transform.release()
        }
    }

    private fun boundedResize(source: Mat, maximumDimension: Int): Mat {
        val largestDimension = max(source.cols(), source.rows())
        if (largestDimension <= maximumDimension) return source
        val scale = maximumDimension.toDouble() / largestDimension
        return Mat().also { result ->
            Imgproc.resize(
                source,
                result,
                Size(
                    max(1.0, source.cols() * scale),
                    max(1.0, source.rows() * scale),
                ),
                0.0,
                0.0,
                Imgproc.INTER_AREA,
            )
        }
    }

    private fun outputEncodingParameters(filter: EnhancementFilter): MatOfInt {
        val quality = when (filter) {
            EnhancementFilter.BLACK_AND_WHITE,
            EnhancementFilter.GRAYSCALE,
            -> MONOCHROME_OUTPUT_JPEG_QUALITY
            EnhancementFilter.ULTRA -> ULTRA_OUTPUT_JPEG_QUALITY
            EnhancementFilter.PHOTO,
            EnhancementFilter.COLOR,
            -> COLOR_OUTPUT_JPEG_QUALITY
            else -> OUTPUT_JPEG_QUALITY
        }
        return MatOfInt(
            Imgcodecs.IMWRITE_JPEG_QUALITY,
            quality,
            Imgcodecs.IMWRITE_JPEG_OPTIMIZE,
            1,
        )
    }

    private companion object {
        const val ENGINE_VERSION = "patram-scanner-v3"
        const val MINIMUM_PREVIEW_DIMENSION = 64
        const val MAXIMUM_PREVIEW_DIMENSION = 1600
        const val PREVIEW_JPEG_QUALITY = 88
        const val OUTPUT_JPEG_QUALITY = 92
        const val COLOR_OUTPUT_JPEG_QUALITY = 93
        const val ULTRA_OUTPUT_JPEG_QUALITY = 94
        const val MONOCHROME_OUTPUT_JPEG_QUALITY = 89
        const val NANOSECONDS_PER_MILLISECOND = 1_000_000.0
        const val MINIMUM_DESKEW_DEGREES = 0.01
    }
}
