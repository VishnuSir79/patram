package `in`.patram.app

import java.io.File
import java.util.Collections
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.pow
import org.opencv.core.Core
import org.opencv.core.CvType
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

internal enum class EnhancementFilter {
    ORIGINAL,
    AUTO,
    MAGIC_COLOR,
    COLOR,
    BLACK_AND_WHITE,
    GRAYSCALE,
    PHOTO;

    companion object {
        fun fromChannel(value: String): EnhancementFilter = when (value) {
            "original" -> ORIGINAL
            "auto" -> AUTO
            "magicColor" -> MAGIC_COLOR
            "color" -> COLOR
            "blackAndWhite" -> BLACK_AND_WHITE
            "grayscale" -> GRAYSCALE
            "photo" -> PHOTO
            else -> throw IllegalArgumentException("Unknown enhancement filter.")
        }
    }
}

internal class ImageEnhancementProcessor(cacheDirectory: File) {
    private val outputDirectory = File(cacheDirectory, "enhancements").also { directory ->
        check(directory.exists() || directory.mkdirs())
    }
    private val outputSequence = AtomicInteger()
    private val uncommittedOutputs = Collections.synchronizedSet(mutableSetOf<String>())

    init {
        Core.setUseOptimized(true)
    }

    fun renderPreview(
        path: String,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
        maximumDimension: Int,
    ): Map<String, Any> {
        require(maximumDimension in MINIMUM_PREVIEW_DIMENSION..MAXIMUM_PREVIEW_DIMENSION)
        val source = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!source.empty())
        val bounded = boundedResize(source, maximumDimension)
        val enhanced = enhance(bounded, filter, recipe)
        val encoded = MatOfByte()
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, PREVIEW_JPEG_QUALITY)
        return try {
            check(Imgcodecs.imencode(".jpg", enhanced, encoded, parameters))
            mapOf(
                "bytes" to encoded.toArray(),
                "hardwareAccelerated" to false,
            )
        } finally {
            parameters.release()
            encoded.release()
            enhanced.release()
            if (bounded !== source) bounded.release()
            source.release()
        }
    }

    fun renderOutput(
        path: String,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
    ): Map<String, Any> {
        val source = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!source.empty())
        val enhanced = enhance(source, filter, recipe)
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, OUTPUT_JPEG_QUALITY)
        val output = File(
            outputDirectory,
            "patram-enhanced-${System.currentTimeMillis()}-${outputSequence.incrementAndGet()}.jpg",
        )
        return try {
            check(!output.exists())
            check(Imgcodecs.imwrite(output.path, enhanced, parameters))
            uncommittedOutputs.add(output.canonicalPath)
            mapOf(
                "path" to output.path,
                "width" to enhanced.cols(),
                "height" to enhanced.rows(),
                "hardwareAccelerated" to false,
            )
        } finally {
            parameters.release()
            enhanced.release()
            source.release()
        }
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

    private fun enhance(
        source: Mat,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
    ): Mat {
        val oriented = applyDeskew(source, recipe.deskewDegrees)
        return try {
            when (filter) {
                EnhancementFilter.ORIGINAL -> oriented.clone()
                EnhancementFilter.BLACK_AND_WHITE -> blackAndWhite(oriented, recipe)
                EnhancementFilter.GRAYSCALE -> grayscale(oriented, recipe)
                EnhancementFilter.AUTO,
                EnhancementFilter.MAGIC_COLOR,
                EnhancementFilter.COLOR,
                EnhancementFilter.PHOTO,
                -> color(oriented, recipe)
            }
        } finally {
            if (oriented !== source) oriented.release()
        }
    }

    private fun color(source: Mat, recipe: EnhancementRecipe): Mat {
        val denoised = reduceColorNoise(source, recipe.noiseReduction)
        val lab = Mat()
        val channels = mutableListOf<Mat>()
        Imgproc.cvtColor(denoised, lab, Imgproc.COLOR_BGR2Lab)
        Core.split(lab, channels)
        val luminance = enhanceLuminance(channels[0], recipe)
        channels[0].release()
        channels[0] = luminance
        Core.merge(channels, lab)
        val result = Mat()
        Imgproc.cvtColor(lab, result, Imgproc.COLOR_Lab2BGR)
        channels.forEach(Mat::release)
        lab.release()
        if (denoised !== source) denoised.release()
        applySaturation(result, recipe.colorSaturation)
        return sharpen(result, recipe.sharpening)
    }

    private fun grayscale(source: Mat, recipe: EnhancementRecipe): Mat {
        val gray = Mat()
        Imgproc.cvtColor(source, gray, Imgproc.COLOR_BGR2GRAY)
        val denoised = reduceMonochromeNoise(gray, recipe.noiseReduction)
        if (denoised !== gray) gray.release()
        val enhanced = enhanceLuminance(denoised, recipe)
        denoised.release()
        return sharpen(enhanced, recipe.sharpening)
    }

    private fun blackAndWhite(source: Mat, recipe: EnhancementRecipe): Mat {
        val gray = grayscale(source, recipe)
        val binary = Mat()
        val smallestDimension = minOf(gray.cols(), gray.rows())
        val proposedBlockSize = max(31, (smallestDimension / 32) or 1)
        val blockSize = proposedBlockSize.coerceAtMost(81)
        Imgproc.adaptiveThreshold(
            gray,
            binary,
            255.0,
            Imgproc.ADAPTIVE_THRESH_GAUSSIAN_C,
            Imgproc.THRESH_BINARY,
            blockSize,
            8.0 - (recipe.backgroundWhitening * 3.0),
        )
        gray.release()
        return binary
    }

    private fun enhanceLuminance(
        source: Mat,
        recipe: EnhancementRecipe,
    ): Mat {
        var current = source.clone()
        val normalizationStrength = max(recipe.shadowRemoval, recipe.backgroundWhitening)
        if (normalizationStrength > MINIMUM_EFFECT_STRENGTH) {
            val background = Mat()
            val normalized = Mat()
            val blended = Mat()
            val smallestDimension = minOf(source.cols(), source.rows())
            val kernelSize = ((smallestDimension / 18).coerceIn(31, 151)) or 1
            Imgproc.GaussianBlur(
                current,
                background,
                Size(kernelSize.toDouble(), kernelSize.toDouble()),
                0.0,
            )
            Core.max(background, Scalar(1.0), background)
            Core.divide(current, background, normalized, 240.0)
            Core.addWeighted(
                current,
                1.0 - normalizationStrength,
                normalized,
                normalizationStrength,
                0.0,
                blended,
            )
            current.release()
            current = blended
            normalized.release()
            background.release()
        }
        if (recipe.adaptiveContrast > MINIMUM_EFFECT_STRENGTH) {
            val contrasted = Mat()
            val clahe = Imgproc.createCLAHE(
                1.0 + (recipe.adaptiveContrast * 2.4),
                Size(8.0, 8.0),
            )
            try {
                clahe.apply(current, contrasted)
            } finally {
                clahe.collectGarbage()
            }
            current.release()
            current = contrasted
        }
        val toned = applyToneCurve(current, recipe)
        current.release()
        return toned
    }

    private fun applyToneCurve(source: Mat, recipe: EnhancementRecipe): Mat {
        val values = ByteArray(TONE_VALUE_COUNT)
        for (index in values.indices) {
            val input = index / 255.0
            val lifted = input +
                (recipe.shadowRemoval * 0.12 * (1.0 - input).pow(2.0))
            val recovered = lifted -
                (recipe.highlightRecovery * 0.08 * lifted.pow(2.0))
            val gamma = 1.0 - (recipe.adaptiveBrightness * 0.25)
            var output = recovered.coerceIn(0.0, 1.0).pow(gamma)
            if (output > 0.5) {
                output += recipe.backgroundWhitening * 0.55 * (1.0 - output)
            }
            values[index] = (output.coerceIn(0.0, 1.0) * 255.0).toInt().toByte()
        }
        val lookup = Mat(1, TONE_VALUE_COUNT, CvType.CV_8UC1)
        val result = Mat()
        return try {
            lookup.put(0, 0, values)
            Core.LUT(source, lookup, result)
            result
        } finally {
            lookup.release()
        }
    }

    private fun reduceColorNoise(source: Mat, strength: Double): Mat {
        if (strength <= MINIMUM_EFFECT_STRENGTH) return source
        val result = Mat()
        val sigma = 18.0 + (strength * 24.0)
        Imgproc.bilateralFilter(source, result, 5, sigma, sigma)
        return result
    }

    private fun reduceMonochromeNoise(source: Mat, strength: Double): Mat {
        if (strength <= MINIMUM_EFFECT_STRENGTH) return source
        return Mat().also { result -> Imgproc.medianBlur(source, result, 3) }
    }

    private fun applySaturation(image: Mat, strength: Double) {
        if (strength <= MINIMUM_EFFECT_STRENGTH) return
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        Imgproc.cvtColor(image, hsv, Imgproc.COLOR_BGR2HSV)
        Core.split(hsv, channels)
        Core.multiply(
            channels[1],
            Scalar(1.0 + (strength * 0.35)),
            channels[1],
        )
        Core.merge(channels, hsv)
        Imgproc.cvtColor(hsv, image, Imgproc.COLOR_HSV2BGR)
        channels.forEach(Mat::release)
        hsv.release()
    }

    private fun sharpen(source: Mat, strength: Double): Mat {
        if (strength <= MINIMUM_EFFECT_STRENGTH) return source
        val blurred = Mat()
        val result = Mat()
        Imgproc.GaussianBlur(source, blurred, Size(3.0, 3.0), 0.0)
        Core.addWeighted(
            source,
            1.0 + (strength * 0.65),
            blurred,
            -(strength * 0.65),
            0.0,
            result,
        )
        blurred.release()
        source.release()
        return result
    }

    private fun applyDeskew(source: Mat, degrees: Double): Mat {
        if (abs(degrees) <= MINIMUM_DESKEW_DEGREES) return source
        val center = Point(source.cols() / 2.0, source.rows() / 2.0)
        val transform = Imgproc.getRotationMatrix2D(center, degrees, 1.0)
        val result = Mat()
        return try {
            Imgproc.warpAffine(
                source,
                result,
                transform,
                Size(source.cols().toDouble(), source.rows().toDouble()),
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

    private companion object {
        const val MINIMUM_PREVIEW_DIMENSION = 64
        const val MAXIMUM_PREVIEW_DIMENSION = 1600
        const val PREVIEW_JPEG_QUALITY = 88
        const val OUTPUT_JPEG_QUALITY = 92
        const val TONE_VALUE_COUNT = 256
        const val MINIMUM_EFFECT_STRENGTH = 0.001
        const val MINIMUM_DESKEW_DEGREES = 0.01
    }
}
