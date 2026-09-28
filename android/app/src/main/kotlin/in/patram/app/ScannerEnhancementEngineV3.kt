package `in`.patram.app

import kotlin.math.max
import kotlin.math.min
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.imgproc.Imgproc

internal data class V3EnhancementResult(
    val image: Mat,
    val pipelineId: String,
)

internal data class V3EnhancementDiagnostics(
    val illumination: Mat,
    val white: Mat,
    val magic: Mat,
    val ultra: Mat,
    val ocrInput: Mat,
) {
    fun release() {
        ocrInput.release()
        ultra.release()
        magic.release()
        white.release()
        illumination.release()
    }
}

/**
 * Scanner Engine V3 photometric and mode-specific rendering pipeline.
 * All modes start with the same full-resolution exposure, white-balance, and
 * illumination model. The mode branch is the first intentional divergence.
 */
internal class ScannerEnhancementEngineV3 {
    fun render(
        source: Mat,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
    ): V3EnhancementResult {
        require(!source.empty() && source.channels() == 3)
        val base = PhotometricBase.create(source)
        return try {
            val image = when (filter) {
                EnhancementFilter.ORIGINAL -> source.clone()
                EnhancementFilter.BLACK_AND_WHITE -> renderWhite(base)
                EnhancementFilter.MAGIC_COLOR -> renderMagic(base, recipe)
                EnhancementFilter.ULTRA -> {
                    val ultraGray = renderUltraGray(base, recipe)
                    try {
                        grayToBgr(ultraGray)
                    } finally {
                        ultraGray.release()
                    }
                }
                EnhancementFilter.GRAYSCALE -> renderGrayscale(base)
                EnhancementFilter.AUTO -> renderAuto(base, recipe)
                EnhancementFilter.COLOR -> renderColor(base, recipe)
                EnhancementFilter.PHOTO -> renderPhoto(base, recipe)
            }
            V3EnhancementResult(image = image, pipelineId = filter.channelValue)
        } finally {
            base.release()
        }
    }

    /** Full-resolution OCR image produced by the same Ultra branch used in UI/export. */
    fun renderOcrInput(source: Mat): Mat {
        require(!source.empty())
        val color = if (source.channels() == 3) {
            source
        } else {
            Mat().also { output ->
                Imgproc.cvtColor(source, output, Imgproc.COLOR_GRAY2BGR)
            }
        }
        val base = PhotometricBase.create(color)
        return try {
            renderUltraGray(base, OCR_RECIPE)
        } finally {
            base.release()
            if (color !== source) color.release()
        }
    }

    fun diagnostics(
        source: Mat,
        magicRecipe: EnhancementRecipe,
        ultraRecipe: EnhancementRecipe,
    ): V3EnhancementDiagnostics {
        val base = PhotometricBase.create(source)
        return try {
            val illumination = normalizeForDisplay(base.illumination)
            val white = renderWhite(base)
            val magic = renderMagic(base, magicRecipe)
            val ultraGray = renderUltraGray(base, ultraRecipe)
            val ultra = grayToBgr(ultraGray)
            V3EnhancementDiagnostics(
                illumination = illumination,
                white = white,
                magic = magic,
                ultra = ultra,
                ocrInput = ultraGray,
            )
        } finally {
            base.release()
        }
    }

    private fun renderWhite(base: PhotometricBase): Mat {
        val ink = createSauvolaInkMask(base.normalizedLuminance)
        val supportedInk = Mat()
        val output = Mat(base.normalizedLuminance.size(), CvType.CV_8UC1)
        val black = Mat.zeros(base.normalizedLuminance.size(), CvType.CV_8UC1)
        val supportKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_CROSS,
            Size(WHITE_STROKE_SUPPORT, WHITE_STROKE_SUPPORT),
        )
        return try {
            Imgproc.dilate(ink, supportedInk, supportKernel)
            output.setTo(Scalar.all(255.0))
            black.copyTo(output, supportedInk)
            grayToBgr(output)
        } finally {
            supportKernel.release()
            black.release()
            output.release()
            supportedInk.release()
            ink.release()
        }
    }

    private fun renderMagic(base: PhotometricBase, recipe: EnhancementRecipe): Mat {
        val lab = Mat()
        val channels = mutableListOf<Mat>()
        val retinex = multiScaleRetinex(base.normalizedLuminance)
        val retinexDetail = Mat()
        val localContrast = Mat()
        val continuousLuminance = Mat()
        val flatPaper = Mat()
        val textLuminance = Mat()
        val paperLifted = Mat()
        val paperMask = createPaperMask(base)
        val inkMask = createSauvolaInkMask(base.normalizedLuminance)
        val colorMask = createColorMask(base.balancedColor)
        val neutral = Mat()
        val neutralized = Mat()
        val rendered = Mat()
        val paperDenoised = Mat()
        val saturated = Mat()
        val clahe = Imgproc.createCLAHE(
            MAGIC_LOCAL_CONTRAST_LIMIT,
            Size(MAGIC_LOCAL_CONTRAST_GRID, MAGIC_LOCAL_CONTRAST_GRID),
        )
        return try {
            Imgproc.cvtColor(base.balancedColor, lab, Imgproc.COLOR_BGR2Lab)
            Core.split(lab, channels)
            val retinexStrength = MAGIC_RETINEX_DETAIL_MINIMUM +
                (recipe.adaptiveContrast * MAGIC_RETINEX_DETAIL_RANGE)
            Core.addWeighted(
                base.normalizedLuminance,
                1.0,
                retinex,
                retinexStrength,
                -retinexStrength * RETINEX_NEUTRAL,
                retinexDetail,
            )
            clahe.apply(retinexDetail, localContrast)
            Core.addWeighted(
                retinexDetail,
                MAGIC_CONTINUOUS_TONE_WEIGHT,
                localContrast,
                1.0 - MAGIC_CONTINUOUS_TONE_WEIGHT,
                0.0,
                continuousLuminance,
            )
            Imgproc.bilateralFilter(
                base.normalizedLuminance,
                flatPaper,
                MAGIC_PAPER_DENOISE_DIAMETER,
                MAGIC_PAPER_DENOISE_COLOR_SIGMA,
                MAGIC_PAPER_DENOISE_SPACE_SIGMA,
            )
            val paperLift = MAGIC_PAPER_LIFT_MINIMUM +
                (recipe.backgroundWhitening * MAGIC_PAPER_LIFT_RANGE) +
                (recipe.shadowRemoval * MAGIC_SHADOW_LIFT_RANGE)
            flatPaper.convertTo(
                paperLifted,
                flatPaper.type(),
                1.0 - paperLift,
                255.0 * paperLift,
            )
            paperLifted.copyTo(continuousLuminance, paperMask)
            Core.min(continuousLuminance, localContrast, textLuminance)
            textLuminance.copyTo(continuousLuminance, inkMask)
            continuousLuminance.copyTo(channels[0])

            neutral.create(channels[1].size(), channels[1].type())
            neutral.setTo(Scalar.all(LAB_NEUTRAL))
            for (index in 1..2) {
                val paperMean = if (Core.countNonZero(paperMask) > 0) {
                    Core.mean(channels[index], paperMask).`val`[0]
                } else {
                    Core.mean(channels[index]).`val`[0]
                }
                Core.add(
                    channels[index],
                    Scalar.all(LAB_NEUTRAL - paperMean),
                    channels[index],
                )
                Core.addWeighted(
                    channels[index],
                    MAGIC_PAPER_CHROMA_REMAINDER,
                    neutral,
                    1.0 - MAGIC_PAPER_CHROMA_REMAINDER,
                    0.0,
                    neutralized,
                )
                neutralized.copyTo(channels[index], paperMask)
            }
            Core.merge(channels, lab)
            Imgproc.cvtColor(lab, rendered, Imgproc.COLOR_Lab2BGR)
            Imgproc.bilateralFilter(
                rendered,
                paperDenoised,
                MAGIC_COLOR_DENOISE_DIAMETER,
                MAGIC_COLOR_DENOISE_SIGMA,
                MAGIC_COLOR_DENOISE_SIGMA,
            )
            paperDenoised.copyTo(rendered, paperMask)
            recoverSelectiveSaturation(rendered, recipe.colorSaturation, saturated)
            saturated.copyTo(rendered, colorMask)
            rendered.clone()
        } finally {
            clahe.collectGarbage()
            saturated.release()
            paperDenoised.release()
            rendered.release()
            neutralized.release()
            neutral.release()
            colorMask.release()
            inkMask.release()
            paperMask.release()
            paperLifted.release()
            textLuminance.release()
            flatPaper.release()
            continuousLuminance.release()
            localContrast.release()
            retinexDetail.release()
            retinex.release()
            channels.forEach(Mat::release)
            lab.release()
        }
    }

    private fun renderUltraGray(base: PhotometricBase, recipe: EnhancementRecipe): Mat {
        val inkMask = createSauvolaInkMask(base.normalizedLuminance)
        val supportedInk = Mat()
        val strokeBackground = Mat()
        val strokeSignal = Mat()
        val recoveredStroke = Mat()
        val localContrast = Mat()
        val darknessPreserved = Mat()
        val textBase = Mat()
        val blurred = Mat()
        val sharpened = Mat()
        val protectedText = Mat()
        val output = Mat(base.normalizedLuminance.size(), CvType.CV_8UC1)
        val supportKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_CROSS,
            Size(ULTRA_STROKE_SUPPORT, ULTRA_STROKE_SUPPORT),
        )
        val recoveryKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(ULTRA_STROKE_BACKGROUND, ULTRA_STROKE_BACKGROUND),
        )
        val clahe = Imgproc.createCLAHE(
            ULTRA_LOCAL_CONTRAST_MINIMUM +
                (recipe.adaptiveContrast * ULTRA_LOCAL_CONTRAST_RANGE),
            Size(ULTRA_LOCAL_CONTRAST_GRID, ULTRA_LOCAL_CONTRAST_GRID),
        )
        return try {
            Imgproc.dilate(inkMask, supportedInk, supportKernel)
            Imgproc.morphologyEx(
                base.normalizedLuminance,
                strokeBackground,
                Imgproc.MORPH_CLOSE,
                recoveryKernel,
            )
            Core.subtract(strokeBackground, base.normalizedLuminance, strokeSignal)
            Core.multiply(
                strokeSignal,
                Scalar.all(
                    ULTRA_STROKE_RECOVERY_BASE +
                        (recipe.highlightRecovery * ULTRA_STROKE_RECOVERY_RANGE),
                ),
                recoveredStroke,
            )
            Imgproc.threshold(
                recoveredStroke,
                recoveredStroke,
                ULTRA_MAXIMUM_STROKE_DARKENING,
                255.0,
                Imgproc.THRESH_TRUNC,
            )
            clahe.apply(base.normalizedLuminance, localContrast)
            Core.min(localContrast, base.normalizedLuminance, darknessPreserved)
            Core.subtract(darknessPreserved, recoveredStroke, textBase)
            textBase.convertTo(
                textBase,
                textBase.type(),
                ULTRA_INK_DENSITY_SCALE,
                ULTRA_INK_DENSITY_OFFSET,
            )
            Imgproc.GaussianBlur(
                textBase,
                blurred,
                Size(0.0, 0.0),
                ULTRA_SHARPEN_SIGMA,
            )
            Core.addWeighted(
                textBase,
                1.0 + (recipe.sharpening * ULTRA_SHARPEN_GAIN_RANGE),
                blurred,
                -(recipe.sharpening * ULTRA_SHARPEN_GAIN_RANGE),
                0.0,
                sharpened,
            )
            Core.min(sharpened, textBase, protectedText)
            output.setTo(
                Scalar.all(
                    ULTRA_PAPER_MINIMUM +
                        (recipe.backgroundWhitening * ULTRA_PAPER_RANGE),
                ),
            )
            darknessPreserved.copyTo(output, supportedInk)
            protectedText.copyTo(output, inkMask)
            output.clone()
        } finally {
            clahe.collectGarbage()
            recoveryKernel.release()
            supportKernel.release()
            output.release()
            protectedText.release()
            sharpened.release()
            blurred.release()
            textBase.release()
            darknessPreserved.release()
            localContrast.release()
            recoveredStroke.release()
            strokeSignal.release()
            strokeBackground.release()
            supportedInk.release()
            inkMask.release()
        }
    }

    private fun renderGrayscale(base: PhotometricBase): Mat {
        return grayToBgr(base.normalizedLuminance)
    }

    private fun renderAuto(base: PhotometricBase, recipe: EnhancementRecipe): Mat {
        val magic = renderMagic(base, recipe)
        val output = Mat()
        return try {
            Core.addWeighted(
                base.balancedColor,
                AUTO_NATURAL_WEIGHT,
                magic,
                1.0 - AUTO_NATURAL_WEIGHT,
                0.0,
                output,
            )
            output.clone()
        } finally {
            output.release()
            magic.release()
        }
    }

    private fun renderColor(base: PhotometricBase, recipe: EnhancementRecipe): Mat {
        val lab = Mat()
        val channels = mutableListOf<Mat>()
        val output = Mat()
        val saturated = Mat()
        return try {
            Imgproc.cvtColor(base.balancedColor, lab, Imgproc.COLOR_BGR2Lab)
            Core.split(lab, channels)
            base.normalizedLuminance.copyTo(channels[0])
            Core.merge(channels, lab)
            Imgproc.cvtColor(lab, output, Imgproc.COLOR_Lab2BGR)
            recoverSelectiveSaturation(output, recipe.colorSaturation, saturated)
            saturated.clone()
        } finally {
            saturated.release()
            output.release()
            channels.forEach(Mat::release)
            lab.release()
        }
    }

    private fun renderPhoto(base: PhotometricBase, recipe: EnhancementRecipe): Mat {
        val denoised = Mat()
        val saturated = Mat()
        return try {
            Imgproc.bilateralFilter(
                base.balancedColor,
                denoised,
                PHOTO_DENOISE_DIAMETER,
                PHOTO_DENOISE_SIGMA,
                PHOTO_DENOISE_SIGMA,
            )
            recoverSelectiveSaturation(
                denoised,
                recipe.colorSaturation * PHOTO_SATURATION_SCALE,
                saturated,
            )
            saturated.clone()
        } finally {
            saturated.release()
            denoised.release()
        }
    }

    private fun createPaperMask(base: PhotometricBase): Mat {
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        val lowSaturation = Mat()
        val bright = Mat()
        val localMean = Mat()
        val texture = Mat()
        val textureDensity = Mat()
        val lowTexture = Mat()
        val chromaticPaper = Mat()
        val paper = Mat()
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(PAPER_MASK_CLOSE_KERNEL, PAPER_MASK_CLOSE_KERNEL),
        )
        return try {
            Imgproc.cvtColor(base.balancedColor, hsv, Imgproc.COLOR_BGR2HSV)
            Core.split(hsv, channels)
            Imgproc.threshold(
                channels[1],
                lowSaturation,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY_INV + Imgproc.THRESH_OTSU,
            )
            Imgproc.threshold(
                base.normalizedLuminance,
                bright,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
            Imgproc.GaussianBlur(
                base.normalizedLuminance,
                localMean,
                Size(0.0, 0.0),
                PAPER_TEXTURE_SIGMA,
            )
            Core.absdiff(base.normalizedLuminance, localMean, texture)
            Imgproc.blur(
                texture,
                textureDensity,
                Size(PAPER_TEXTURE_WINDOW, PAPER_TEXTURE_WINDOW),
            )
            Imgproc.threshold(
                textureDensity,
                lowTexture,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY_INV + Imgproc.THRESH_OTSU,
            )
            Core.bitwise_or(lowSaturation, bright, chromaticPaper)
            Core.bitwise_and(chromaticPaper, lowTexture, paper)
            Imgproc.morphologyEx(
                paper,
                paper,
                Imgproc.MORPH_CLOSE,
                kernel,
                org.opencv.core.Point(-1.0, -1.0),
                PAPER_MASK_CLOSE_ITERATIONS,
            )
            paper.clone()
        } finally {
            kernel.release()
            paper.release()
            chromaticPaper.release()
            lowTexture.release()
            textureDensity.release()
            texture.release()
            localMean.release()
            bright.release()
            lowSaturation.release()
            channels.forEach(Mat::release)
            hsv.release()
        }
    }

    private fun createColorMask(source: Mat): Mat {
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        val saturation = Mat()
        val notHighlight = Mat()
        val color = Mat()
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(COLOR_MASK_CLOSE_KERNEL, COLOR_MASK_CLOSE_KERNEL),
        )
        return try {
            Imgproc.cvtColor(source, hsv, Imgproc.COLOR_BGR2HSV)
            Core.split(hsv, channels)
            Imgproc.threshold(
                channels[1],
                saturation,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
            Imgproc.threshold(
                channels[2],
                notHighlight,
                COLOR_HIGHLIGHT_LIMIT,
                255.0,
                Imgproc.THRESH_BINARY_INV,
            )
            Core.bitwise_and(saturation, notHighlight, color)
            Imgproc.morphologyEx(color, color, Imgproc.MORPH_CLOSE, kernel)
            Imgproc.dilate(color, color, kernel)
            color.clone()
        } finally {
            kernel.release()
            color.release()
            notHighlight.release()
            saturation.release()
            channels.forEach(Mat::release)
            hsv.release()
        }
    }

    private fun createSauvolaInkMask(normalized: Mat): Mat {
        val sourceFloat = Mat()
        val localMean = Mat()
        val squared = Mat()
        val localSquaredMean = Mat()
        val meanSquared = Mat()
        val variance = Mat()
        val deviation = Mat()
        val factor = Mat()
        val threshold = Mat()
        val mask = Mat()
        val blackHat = Mat()
        val faintInk = Mat()
        val strokeKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(SAUVOLA_STROKE_BACKGROUND, SAUVOLA_STROKE_BACKGROUND),
        )
        val closeKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_CROSS,
            Size(SAUVOLA_STROKE_CLOSE, SAUVOLA_STROKE_CLOSE),
        )
        return try {
            normalized.convertTo(sourceFloat, CvType.CV_32FC1)
            val windowSize = sauvolaWindow(normalized).toDouble()
            val window = Size(windowSize, windowSize)
            Imgproc.boxFilter(sourceFloat, localMean, CvType.CV_32FC1, window)
            Core.multiply(sourceFloat, sourceFloat, squared)
            Imgproc.boxFilter(
                squared,
                localSquaredMean,
                CvType.CV_32FC1,
                window,
            )
            Core.multiply(localMean, localMean, meanSquared)
            Core.subtract(localSquaredMean, meanSquared, variance)
            Core.max(variance, Scalar.all(0.0), variance)
            Core.sqrt(variance, deviation)
            Core.multiply(deviation, Scalar.all(1.0 / SAUVOLA_DYNAMIC_RANGE), factor)
            Core.subtract(factor, Scalar.all(1.0), factor)
            Core.multiply(factor, Scalar.all(SAUVOLA_SENSITIVITY), factor)
            Core.add(factor, Scalar.all(1.0), factor)
            Core.multiply(localMean, factor, threshold)
            Core.compare(sourceFloat, threshold, mask, Core.CMP_LT)

            Imgproc.morphologyEx(
                normalized,
                blackHat,
                Imgproc.MORPH_BLACKHAT,
                strokeKernel,
            )
            Imgproc.threshold(
                blackHat,
                faintInk,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
            Core.bitwise_or(mask, faintInk, mask)
            Imgproc.morphologyEx(mask, mask, Imgproc.MORPH_CLOSE, closeKernel)
            mask.clone()
        } finally {
            closeKernel.release()
            strokeKernel.release()
            faintInk.release()
            blackHat.release()
            mask.release()
            threshold.release()
            factor.release()
            deviation.release()
            variance.release()
            meanSquared.release()
            localSquaredMean.release()
            squared.release()
            localMean.release()
            sourceFloat.release()
        }
    }

    private fun multiScaleRetinex(gray: Mat): Mat {
        val analysis = boundedResize(gray, RETINEX_MAXIMUM_DIMENSION)
        val sourceFloat = Mat()
        val logSource = Mat()
        val accumulated = Mat.zeros(analysis.size(), CvType.CV_32FC1)
        val blurred = Mat()
        val logIllumination = Mat()
        val detail = Mat()
        val encoded = Mat()
        return try {
            analysis.convertTo(sourceFloat, CvType.CV_32FC1)
            Core.add(sourceFloat, Scalar.all(1.0), sourceFloat)
            Core.log(sourceFloat, logSource)
            for (sigma in RETINEX_SCALES) {
                Imgproc.GaussianBlur(sourceFloat, blurred, Size(0.0, 0.0), sigma)
                Core.add(blurred, Scalar.all(1.0), blurred)
                Core.log(blurred, logIllumination)
                Core.subtract(logSource, logIllumination, detail)
                Core.add(accumulated, detail, accumulated)
            }
            Core.multiply(
                accumulated,
                Scalar.all(RETINEX_GAIN / RETINEX_SCALES.size),
                accumulated,
            )
            Core.add(accumulated, Scalar.all(RETINEX_NEUTRAL), accumulated)
            accumulated.convertTo(encoded, CvType.CV_8UC1)
            if (encoded.size() == gray.size()) {
                encoded.clone()
            } else {
                Mat().also { output ->
                    Imgproc.resize(
                        encoded,
                        output,
                        gray.size(),
                        0.0,
                        0.0,
                        Imgproc.INTER_CUBIC,
                    )
                }
            }
        } finally {
            encoded.release()
            detail.release()
            logIllumination.release()
            blurred.release()
            accumulated.release()
            logSource.release()
            sourceFloat.release()
            if (analysis !== gray) analysis.release()
        }
    }

    private fun recoverSelectiveSaturation(
        source: Mat,
        requestedStrength: Double,
        destination: Mat,
    ) {
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        try {
            Imgproc.cvtColor(source, hsv, Imgproc.COLOR_BGR2HSV)
            Core.split(hsv, channels)
            channels[1].convertTo(
                channels[1],
                channels[1].type(),
                1.0 + (requestedStrength * MAGIC_SATURATION_RECOVERY),
            )
            Core.merge(channels, hsv)
            Imgproc.cvtColor(hsv, destination, Imgproc.COLOR_HSV2BGR)
        } finally {
            channels.forEach(Mat::release)
            hsv.release()
        }
    }

    private fun normalizeForDisplay(source: Mat): Mat {
        return Mat().also { output ->
            Core.normalize(source, output, 0.0, 255.0, Core.NORM_MINMAX)
        }
    }

    private fun grayToBgr(gray: Mat): Mat {
        return Mat().also { output ->
            Imgproc.cvtColor(gray, output, Imgproc.COLOR_GRAY2BGR)
        }
    }

    private fun sauvolaWindow(source: Mat): Int {
        return ((min(source.cols(), source.rows()) / SAUVOLA_WINDOW_DIVISOR)
            .coerceIn(MINIMUM_SAUVOLA_WINDOW, MAXIMUM_SAUVOLA_WINDOW)) or 1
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

    private class PhotometricBase private constructor(
        val balancedColor: Mat,
        val luminance: Mat,
        val illumination: Mat,
        val normalizedLuminance: Mat,
    ) {
        fun release() {
            normalizedLuminance.release()
            illumination.release()
            luminance.release()
            balancedColor.release()
        }

        companion object {
            fun create(source: Mat): PhotometricBase {
                val balanced = balanceExposureAndColor(source)
                val luminance = Mat()
                val illumination = Mat()
                val normalized = Mat()
                try {
                    Imgproc.cvtColor(balanced, luminance, Imgproc.COLOR_BGR2GRAY)
                    estimateIllumination(luminance, illumination)
                    val safeIllumination = illumination.clone()
                    try {
                        Core.max(safeIllumination, Scalar.all(1.0), safeIllumination)
                        Core.divide(
                            luminance,
                            safeIllumination,
                            normalized,
                            PHOTOMETRIC_PAPER_TARGET,
                        )
                    } finally {
                        safeIllumination.release()
                    }
                    return PhotometricBase(
                        balancedColor = balanced,
                        luminance = luminance,
                        illumination = illumination,
                        normalizedLuminance = normalized,
                    )
                } catch (error: Throwable) {
                    normalized.release()
                    illumination.release()
                    luminance.release()
                    balanced.release()
                    throw error
                }
            }

            private fun balanceExposureAndColor(source: Mat): Mat {
                val channels = mutableListOf<Mat>()
                val output = Mat()
                val luminance = Mat()
                val exposureBalanced = Mat()
                try {
                    Core.split(source, channels)
                    val means = channels.map { channel -> Core.mean(channel).`val`[0] }
                    val target = means.average().coerceAtLeast(1.0)
                    val balancedChannels = channels.mapIndexed { index, channel ->
                        Mat().also { balanced ->
                            val gain = (target / max(1.0, means[index]))
                                .coerceIn(MINIMUM_WHITE_BALANCE_GAIN, MAXIMUM_WHITE_BALANCE_GAIN)
                            channel.convertTo(balanced, channel.type(), gain)
                        }
                    }
                    try {
                        Core.merge(balancedChannels, output)
                    } finally {
                        balancedChannels.forEach(Mat::release)
                    }
                    Imgproc.cvtColor(output, luminance, Imgproc.COLOR_BGR2GRAY)
                    val meanLuminance = Core.mean(luminance).`val`[0].coerceAtLeast(1.0)
                    val exposureGain = (EXPOSURE_LUMINANCE_TARGET / meanLuminance)
                        .coerceIn(MINIMUM_EXPOSURE_GAIN, MAXIMUM_EXPOSURE_GAIN)
                    output.convertTo(exposureBalanced, output.type(), exposureGain)
                    return exposureBalanced.clone()
                } finally {
                    exposureBalanced.release()
                    luminance.release()
                    output.release()
                    channels.forEach(Mat::release)
                }
            }

            private fun estimateIllumination(gray: Mat, destination: Mat) {
                val analysis = bounded(gray, ILLUMINATION_MAXIMUM_DIMENSION)
                val closed = Mat()
                val smoothed = Mat()
                val kernelSize = ((min(analysis.cols(), analysis.rows()) /
                    ILLUMINATION_KERNEL_DIVISOR).coerceIn(
                    MINIMUM_ILLUMINATION_KERNEL,
                    MAXIMUM_ILLUMINATION_KERNEL,
                )) or 1
                val kernel = Imgproc.getStructuringElement(
                    Imgproc.MORPH_ELLIPSE,
                    Size(kernelSize.toDouble(), kernelSize.toDouble()),
                )
                try {
                    Imgproc.morphologyEx(analysis, closed, Imgproc.MORPH_CLOSE, kernel)
                    Imgproc.GaussianBlur(
                        closed,
                        smoothed,
                        Size(0.0, 0.0),
                        ILLUMINATION_BLUR_SIGMA,
                    )
                    if (smoothed.size() == gray.size()) {
                        smoothed.copyTo(destination)
                    } else {
                        Imgproc.resize(
                            smoothed,
                            destination,
                            gray.size(),
                            0.0,
                            0.0,
                            Imgproc.INTER_CUBIC,
                        )
                    }
                } finally {
                    kernel.release()
                    smoothed.release()
                    closed.release()
                    if (analysis !== gray) analysis.release()
                }
            }

            private fun bounded(source: Mat, maximumDimension: Int): Mat {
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
        }
    }

    private companion object {
        const val PHOTOMETRIC_PAPER_TARGET = 242.0
        const val MINIMUM_WHITE_BALANCE_GAIN = 0.78
        const val MAXIMUM_WHITE_BALANCE_GAIN = 1.28
        const val ILLUMINATION_MAXIMUM_DIMENSION = 1400
        const val ILLUMINATION_KERNEL_DIVISOR = 20
        const val MINIMUM_ILLUMINATION_KERNEL = 31
        const val MAXIMUM_ILLUMINATION_KERNEL = 101
        const val ILLUMINATION_BLUR_SIGMA = 24.0
        const val LAB_NEUTRAL = 128.0
        const val PAPER_TEXTURE_SIGMA = 3.0
        const val PAPER_TEXTURE_WINDOW = 21.0
        const val PAPER_MASK_CLOSE_KERNEL = 11.0
        const val PAPER_MASK_CLOSE_ITERATIONS = 2
        const val COLOR_HIGHLIGHT_LIMIT = 248.0
        const val COLOR_MASK_CLOSE_KERNEL = 5.0
        const val WHITE_STROKE_SUPPORT = 3.0
        const val MAGIC_LOCAL_CONTRAST_LIMIT = 1.5
        const val MAGIC_LOCAL_CONTRAST_GRID = 8.0
        const val MAGIC_RETINEX_DETAIL_MINIMUM = 0.10
        const val MAGIC_RETINEX_DETAIL_RANGE = 0.10
        const val MAGIC_CONTINUOUS_TONE_WEIGHT = 0.80
        const val MAGIC_PAPER_LIFT_MINIMUM = 0.035
        const val MAGIC_PAPER_LIFT_RANGE = 0.055
        const val MAGIC_SHADOW_LIFT_RANGE = 0.035
        const val MAGIC_PAPER_DENOISE_DIAMETER = 5
        const val MAGIC_PAPER_DENOISE_COLOR_SIGMA = 16.0
        const val MAGIC_PAPER_DENOISE_SPACE_SIGMA = 16.0
        const val MAGIC_PAPER_CHROMA_REMAINDER = 0.10
        const val MAGIC_COLOR_DENOISE_DIAMETER = 5
        const val MAGIC_COLOR_DENOISE_SIGMA = 14.0
        const val MAGIC_SATURATION_RECOVERY = 0.30
        const val RETINEX_MAXIMUM_DIMENSION = 1400
        const val RETINEX_NEUTRAL = 128.0
        const val RETINEX_GAIN = 40.0
        val RETINEX_SCALES = doubleArrayOf(16.0, 64.0, 180.0)
        const val ULTRA_STROKE_SUPPORT = 3.0
        const val ULTRA_STROKE_BACKGROUND = 11.0
        const val ULTRA_LOCAL_CONTRAST_MINIMUM = 1.45
        const val ULTRA_LOCAL_CONTRAST_RANGE = 0.75
        const val ULTRA_LOCAL_CONTRAST_GRID = 10.0
        const val ULTRA_STROKE_RECOVERY_BASE = 0.42
        const val ULTRA_STROKE_RECOVERY_RANGE = 0.28
        const val ULTRA_MAXIMUM_STROKE_DARKENING = 18.0
        const val ULTRA_INK_DENSITY_SCALE = 1.08
        const val ULTRA_INK_DENSITY_OFFSET = -14.0
        const val ULTRA_SHARPEN_SIGMA = 0.72
        const val ULTRA_SHARPEN_GAIN_RANGE = 0.24
        const val ULTRA_PAPER_MINIMUM = 247.0
        const val ULTRA_PAPER_RANGE = 5.0
        const val SAUVOLA_WINDOW_DIVISOR = 44
        const val MINIMUM_SAUVOLA_WINDOW = 31
        const val MAXIMUM_SAUVOLA_WINDOW = 91
        const val SAUVOLA_DYNAMIC_RANGE = 128.0
        const val SAUVOLA_SENSITIVITY = 0.22
        const val SAUVOLA_STROKE_BACKGROUND = 11.0
        const val SAUVOLA_STROKE_CLOSE = 3.0
        const val AUTO_NATURAL_WEIGHT = 0.42
        const val PHOTO_DENOISE_DIAMETER = 5
        const val PHOTO_DENOISE_SIGMA = 12.0
        const val PHOTO_SATURATION_SCALE = 0.45
        const val EXPOSURE_LUMINANCE_TARGET = 136.0
        const val MINIMUM_EXPOSURE_GAIN = 0.88
        const val MAXIMUM_EXPOSURE_GAIN = 1.16
        val OCR_RECIPE = EnhancementRecipe(
            adaptiveContrast = 0.74,
            adaptiveBrightness = 0.50,
            shadowRemoval = 0.80,
            highlightRecovery = 0.68,
            noiseReduction = 0.48,
            backgroundWhitening = 0.82,
            sharpening = 0.54,
            colorSaturation = 0.0,
            deskewDegrees = 0.0,
        )
    }
}
