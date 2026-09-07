package `in`.patram.app

import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import org.opencv.android.OpenCVLoader
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfDouble
import org.opencv.core.MatOfInt
import org.opencv.core.MatOfPoint
import org.opencv.core.MatOfPoint2f
import org.opencv.core.Point
import org.opencv.core.Rect
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.core.TermCriteria
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

internal data class DocumentDetectionTuning(
    val edgeThresholdScale: Double = 1.0,
    val cornerConfidenceWeight: Double = 0.08,
    val paperProbabilityWeight: Double = 0.21,
    val aspectRatioWeight: Double = 0.05,
    val textEvidenceWeight: Double = 0.22,
    val backgroundPenaltyScale: Double = 1.0,
) {
    init {
        require(edgeThresholdScale in 0.5..1.5)
        require(cornerConfidenceWeight in 0.0..0.3)
        require(paperProbabilityWeight in 0.0..0.5)
        require(aspectRatioWeight in 0.0..0.3)
        require(textEvidenceWeight in 0.0..0.5)
        require(backgroundPenaltyScale in 0.0..2.0)
    }
}

private val PRODUCTION_DETECTION_TUNING = DocumentDetectionTuning()

internal data class CachedPerspectiveRender(
    val previewBytes: ByteArray,
    val fullResolutionBytes: ByteArray,
)

internal class DocumentVisionProcessor {
    private val fileSequence = AtomicInteger()
    private val geometryDetector = ScannerGeometryEngineV3()

    fun detectFrame(
        luminance: ByteArray,
        width: Int,
        height: Int,
        rowStride: Int,
        rotationDegrees: Int,
        mirrored: Boolean,
        regionHint: List<Double>?,
    ): Map<String, Any> {
        ensureOpenCv()
        require(width > 0 && height > 0 && rowStride >= width)
        require(regionHint == null || regionHint.size == CORNER_VALUE_COUNT)
        val padded = Mat(height, rowStride, CvType.CV_8UC1)
        padded.put(0, 0, luminance)
        val compact = padded.submat(Rect(0, 0, width, height))
        val oriented = rotate(compact, rotationDegrees)
        val matchingPreview = if (mirrored) {
            Mat().also { Core.flip(oriented, it, 1) }
        } else {
            oriented
        }
        val analysisRegion = regionHint?.let { hint ->
            regionFromHint(hint, matchingPreview.size())
        }
        val analysis = analysisRegion?.let(matchingPreview::submat) ?: matchingPreview
        return try {
            val candidate = detectDocument(
                analysis,
                temporalContext = "$width:$height:$rotationDegrees:$mirrored",
                trackingFrame = GeometryTrackingFrame(matchingPreview.size(), analysisRegion),
            ).selected?.let { detected ->
                if (analysisRegion == null) {
                    detected
                } else {
                    mapCandidateToFrame(detected, analysisRegion, matchingPreview.size())
                }
            }
            detectionMap(candidate)
        } finally {
            if (analysis !== matchingPreview) analysis.release()
            if (matchingPreview !== oriented) matchingPreview.release()
            if (oriented !== compact) oriented.release()
            compact.release()
            padded.release()
        }
    }

    fun detectImage(path: String): Map<String, Any> {
        ensureOpenCv()
        val image = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!image.empty())
        val analysis = boundedResize(image, ANALYSIS_MAXIMUM_DIMENSION)
        val gray = Mat()
        val encoded = MatOfByte()
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, PREVIEW_JPEG_QUALITY)
        var preview: Mat? = null
        return try {
            Imgproc.cvtColor(analysis, gray, Imgproc.COLOR_BGR2GRAY)
            val detectionStarted = System.nanoTime()
            val detection = detectDocument(gray, color = analysis).selected
            val detectionTimeMs = (System.nanoTime() - detectionStarted) /
                NANOSECONDS_PER_MILLISECOND
            preview = boundedResize(image, PREVIEW_MAXIMUM_DIMENSION)
            check(Imgcodecs.imencode(".jpg", preview, encoded, parameters))
            HashMap<String, Any>(detectionMap(detection)).apply {
                put("width", image.cols())
                put("height", image.rows())
                put("detectionTimeMs", detectionTimeMs)
                put("preview", encoded.toArray())
            }
        } finally {
            parameters.release()
            encoded.release()
            if (preview !== image) preview?.release()
            gray.release()
            if (analysis !== image) analysis.release()
            image.release()
        }
    }

    internal fun detectCachedImage(
        image: Mat,
        tuning: DocumentDetectionTuning,
    ): Map<String, Any> {
        ensureOpenCv()
        require(!image.empty())
        val analysis = boundedResize(image, ANALYSIS_MAXIMUM_DIMENSION)
        val gray = Mat()
        return try {
            Imgproc.cvtColor(analysis, gray, Imgproc.COLOR_BGR2GRAY)
            val analysisResult = detectDocument(
                gray,
                tuning,
                color = analysis,
                collectDiagnostics = true,
            )
            try {
                val detection = analysisResult.selected
                val bestDiagnostic = analysisResult.diagnostics.maxByOrNull {
                    diagnostic -> diagnostic.score
                }
                HashMap<String, Any>(detectionMap(detection)).apply {
                    put("width", image.cols())
                    put("height", image.rows())
                    putAll(analysisResult.confidences.toMap())
                    put("confidenceSubject", if (detection != null) "selectedPolygon" else
                        if (bestDiagnostic != null) "rejectedCandidate" else "noCandidate")
                    if (detection == null && bestDiagnostic != null) {
                        put("confidence", bestDiagnostic.score)
                        put("candidateScore", bestDiagnostic.score)
                        put("chosenCandidateScore", bestDiagnostic.score)
                        put(
                            "rejectionReason",
                            bestDiagnostic.rejectionReason ?: "below_acceptance_confidence",
                        )
                    }
                    put(
                        "candidateDiagnostics",
                        analysisResult.diagnostics.map(CandidateDiagnostic::toMap),
                    )
                    analysisResult.debugArtifacts?.let { artifacts ->
                        put("illuminationBytes", encodeDiagnostic(artifacts.illumination, ".jpg"))
                        put("debugEdgeBytes", encodeDiagnostic(artifacts.edgeMap, ".png"))
                        put("debugDocumentMaskBytes", encodeDiagnostic(artifacts.paperMask, ".png"))
                        put(
                            "edgeBytes",
                            encodeMaskDiagnostic(
                                artifacts.edgeMap,
                                Scalar(255.0, 210.0, 40.0, 210.0),
                            ),
                        )
                        put(
                            "maskBytes",
                            encodeMaskDiagnostic(
                                artifacts.paperMask,
                                Scalar(55.0, 190.0, 80.0, 72.0),
                            ),
                        )
                        put(
                            "candidateContoursBytes",
                            encodeDiagnostic(artifacts.candidateContours, ".jpg"),
                        )
                        put(
                            "debugCandidateContoursBytes",
                            encodeDiagnostic(artifacts.candidateContours, ".png"),
                        )
                        put(
                            "winningPolygonBytes",
                            encodeDiagnostic(artifacts.winningPolygon, ".jpg"),
                        )
                        put(
                            "debugWinningPolygonBytes",
                            encodeDiagnostic(artifacts.winningPolygon, ".png"),
                        )
                        put(
                            "debugOverlayBytes",
                            encodeDiagnostic(artifacts.winningPolygon, ".jpg"),
                        )
                    }
                }
            } finally {
                analysisResult.debugArtifacts?.release()
            }
        } finally {
            gray.release()
            if (analysis !== image) analysis.release()
        }
    }

    internal fun renderCachedPerspective(
        image: Mat,
        corners: List<Double>,
        maximumDimension: Int,
    ): CachedPerspectiveRender {
        ensureOpenCv()
        require(!image.empty())
        require(corners.size == CORNER_VALUE_COUNT)
        require(maximumDimension in MINIMUM_PREVIEW_DIMENSION..PREVIEW_MAXIMUM_DIMENSION)
        val proposedCorners = listOf(
            Point(corners[0] * (image.cols() - 1), corners[1] * (image.rows() - 1)),
            Point(corners[2] * (image.cols() - 1), corners[3] * (image.rows() - 1)),
            Point(corners[4] * (image.cols() - 1), corners[5] * (image.rows() - 1)),
            Point(corners[6] * (image.cols() - 1), corners[7] * (image.rows() - 1)),
        )
        val corrected = warpDocument(image, proposedCorners)
        val bounded = boundedResize(corrected, maximumDimension)
        val previewEncoded = MatOfByte()
        val previewParameters = MatOfInt(
            Imgcodecs.IMWRITE_JPEG_QUALITY,
            PREVIEW_JPEG_QUALITY,
        )
        val fullResolutionEncoded = MatOfByte()
        val fullResolutionParameters = MatOfInt(
            Imgcodecs.IMWRITE_JPEG_QUALITY,
            OUTPUT_JPEG_QUALITY,
        )
        return try {
            check(
                Imgcodecs.imencode(
                    ".jpg",
                    bounded,
                    previewEncoded,
                    previewParameters,
                ),
            )
            check(
                Imgcodecs.imencode(
                    ".jpg",
                    corrected,
                    fullResolutionEncoded,
                    fullResolutionParameters,
                ),
            )
            CachedPerspectiveRender(
                previewBytes = previewEncoded.toArray(),
                fullResolutionBytes = fullResolutionEncoded.toArray(),
            )
        } finally {
            fullResolutionParameters.release()
            fullResolutionEncoded.release()
            previewParameters.release()
            previewEncoded.release()
            if (bounded !== corrected) bounded.release()
            corrected.release()
        }
    }

    fun correctPerspective(
        path: String,
        corners: List<Double>,
        quarterTurns: Int,
    ): Map<String, Any> {
        ensureOpenCv()
        require(corners.size == CORNER_VALUE_COUNT)
        val original = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!original.empty())
        val oriented = rotate(original, Math.floorMod(quarterTurns, 4) * 90)
        val proposedCorners = listOf(
            Point(corners[0] * (oriented.cols() - 1), corners[1] * (oriented.rows() - 1)),
            Point(corners[2] * (oriented.cols() - 1), corners[3] * (oriented.rows() - 1)),
            Point(corners[4] * (oriented.cols() - 1), corners[5] * (oriented.rows() - 1)),
            Point(corners[6] * (oriented.cols() - 1), corners[7] * (oriented.rows() - 1)),
        )
        val warpStarted = System.nanoTime()
        val finalImage = warpDocument(oriented, proposedCorners)
        val warpTimeMs = (System.nanoTime() - warpStarted) /
            NANOSECONDS_PER_MILLISECOND
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, OUTPUT_JPEG_QUALITY)
        return try {
            val sourceFile = File(path)
            val parent = requireNotNull(sourceFile.parentFile)
            val output = File(
                parent,
                "patram-page-${System.currentTimeMillis()}-${fileSequence.incrementAndGet()}.jpg",
            )
            check(Imgcodecs.imwrite(output.path, finalImage, parameters))
            mapOf(
                "path" to output.path,
                "width" to finalImage.cols(),
                "height" to finalImage.rows(),
                "diagnostics" to mapOf(
                    "sourceWidth" to oriented.cols(),
                    "sourceHeight" to oriented.rows(),
                    "outputWidth" to finalImage.cols(),
                    "outputHeight" to finalImage.rows(),
                    "cropAreaRatio" to (
                        quadrilateralArea(proposedCorners) /
                            max(1.0, oriented.cols().toDouble() * oriented.rows())
                        ),
                    "averageCornerShiftPixels" to 0.0,
                    "refinementTimeMs" to 0L,
                    "warpTimeMs" to warpTimeMs,
                    "warpCount" to 1,
                    "fullResolution" to true,
                    "geometrySource" to "winningPolygon",
                ),
            )
        } finally {
            parameters.release()
            finalImage.release()
            if (oriented !== original) oriented.release()
            original.release()
        }
    }

    fun renderPreview(path: String, maximumDimension: Int): ByteArray {
        ensureOpenCv()
        require(maximumDimension in MINIMUM_PREVIEW_DIMENSION..PREVIEW_MAXIMUM_DIMENSION)
        val image = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!image.empty())
        val preview = boundedResize(image, maximumDimension)
        val encoded = MatOfByte()
        val quality = if (maximumDimension <= THUMBNAIL_MAXIMUM_DIMENSION) {
            THUMBNAIL_JPEG_QUALITY
        } else {
            PREVIEW_JPEG_QUALITY
        }
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, quality)
        return try {
            check(Imgcodecs.imencode(".jpg", preview, encoded, parameters))
            encoded.toArray()
        } finally {
            parameters.release()
            encoded.release()
            if (preview !== image) preview.release()
            image.release()
        }
    }

    private fun encodeDiagnostic(image: Mat, extension: String): ByteArray {
        val output = MatOfByte()
        val parameters = if (extension == ".jpg") {
            MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, PREVIEW_JPEG_QUALITY)
        } else {
            MatOfInt()
        }
        return try {
            check(Imgcodecs.imencode(extension, image, output, parameters))
            output.toArray()
        } finally {
            parameters.release()
            output.release()
        }
    }

    private fun encodeMaskDiagnostic(mask: Mat, color: Scalar): ByteArray {
        val overlay = Mat.zeros(mask.size(), CvType.CV_8UC4)
        return try {
            overlay.setTo(color, mask)
            encodeDiagnostic(overlay, ".png")
        } finally {
            overlay.release()
        }
    }

    private fun refineCapturedDetection(
        image: Mat,
        candidate: DetectionCandidate,
    ): DetectionCandidate {
        val imageWidth = max(1.0, image.cols() - 1.0)
        val imageHeight = max(1.0, image.rows() - 1.0)
        val proposed = candidate.corners.map { point ->
            Point(point.x * imageWidth, point.y * imageHeight)
        }
        val refined = refinePerspectiveCorners(image, proposed)
        val homographyRefined = refineAfterPerspectiveEstimate(image, refined)
        return candidate.copy(
            corners = homographyRefined.map { point ->
                Point(
                    (point.x / imageWidth).coerceIn(0.0, 1.0),
                    (point.y / imageHeight).coerceIn(0.0, 1.0),
                )
            },
        )
    }

    private fun warpDocument(source: Mat, corners: List<Point>): Mat {
        require(isValidPerspectiveGeometry(corners, source.size()))
        val sourcePoints = MatOfPoint2f(*corners.toTypedArray())
        val topWidth = distance(corners[0], corners[1])
        val bottomWidth = distance(corners[3], corners[2])
        val leftHeight = distance(corners[0], corners[3])
        val rightHeight = distance(corners[1], corners[2])
        val width = max(topWidth, bottomWidth).roundToInt().coerceIn(
            MINIMUM_OUTPUT_DIMENSION,
            max(source.cols(), source.rows()),
        )
        val height = max(leftHeight, rightHeight).roundToInt().coerceIn(
            MINIMUM_OUTPUT_DIMENSION,
            max(source.cols(), source.rows()),
        )
        val destinationPoints = MatOfPoint2f(
            Point(0.0, 0.0),
            Point((width - 1).toDouble(), 0.0),
            Point((width - 1).toDouble(), (height - 1).toDouble()),
            Point(0.0, (height - 1).toDouble()),
        )
        val transform = Imgproc.getPerspectiveTransform(sourcePoints, destinationPoints)
        val inverseTransform = Mat()
        val result = Mat()
        return try {
            check(Core.checkRange(transform))
            check(abs(Core.determinant(transform)) >= MINIMUM_HOMOGRAPHY_DETERMINANT)
            Core.invert(transform, inverseTransform, Core.DECOMP_SVD)
            check(Core.checkRange(inverseTransform))
            val conditionEstimate = Core.norm(transform, Core.NORM_INF) *
                Core.norm(inverseTransform, Core.NORM_INF)
            check(conditionEstimate.isFinite())
            check(conditionEstimate <= MAXIMUM_HOMOGRAPHY_CONDITION)
            Imgproc.warpPerspective(
                source,
                result,
                transform,
                Size(width.toDouble(), height.toDouble()),
                Imgproc.INTER_CUBIC,
                Core.BORDER_REPLICATE,
            )
            result
        } finally {
            inverseTransform.release()
            transform.release()
            destinationPoints.release()
            sourcePoints.release()
        }
    }

    /**
     * Validates the first homography in rectified space. A residual desk strip is
     * removed only when a long, coherent boundary is found near an output edge;
     * weak or local edges leave the original geometry untouched.
     */
    private fun refineAfterPerspectiveEstimate(
        source: Mat,
        corners: List<Point>,
    ): List<Point> {
        if (!isValidPerspectiveGeometry(corners, source.size())) return corners
        val preliminary = warpDocument(source, corners)
        val analysis = boundedResize(
            preliminary,
            SECOND_PASS_MAXIMUM_DIMENSION,
        )
        val gray = Mat()
        val blurred = Mat()
        val gradientX = Mat()
        val gradientY = Mat()
        val absoluteX = Mat()
        val absoluteY = Mat()
        val gradient = Mat()
        val canny = Mat()
        val response = Mat()
        val thresholdProbe = Mat()
        val destinationPoints = MatOfPoint2f(
            Point(0.0, 0.0),
            Point((preliminary.cols() - 1).toDouble(), 0.0),
            Point(
                (preliminary.cols() - 1).toDouble(),
                (preliminary.rows() - 1).toDouble(),
            ),
            Point(0.0, (preliminary.rows() - 1).toDouble()),
        )
        val sourcePoints = MatOfPoint2f(*corners.toTypedArray())
        val inverseHomography = Imgproc.getPerspectiveTransform(
            destinationPoints,
            sourcePoints,
        )
        val adjustedDestination = MatOfPoint2f()
        val mapped = MatOfPoint2f()
        return try {
            if (analysis.channels() == 1) {
                analysis.copyTo(gray)
            } else {
                Imgproc.cvtColor(analysis, gray, Imgproc.COLOR_BGR2GRAY)
            }
            Imgproc.GaussianBlur(gray, blurred, Size(3.0, 3.0), 0.0)
            Imgproc.Scharr(blurred, gradientX, CvType.CV_16S, 1, 0)
            Imgproc.Scharr(blurred, gradientY, CvType.CV_16S, 0, 1)
            Core.convertScaleAbs(gradientX, absoluteX)
            Core.convertScaleAbs(gradientY, absoluteY)
            Core.addWeighted(absoluteX, 0.5, absoluteY, 0.5, 0.0, gradient)
            val dataDrivenThreshold = Imgproc.threshold(
                gradient,
                thresholdProbe,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            ).coerceAtLeast(SECOND_PASS_MINIMUM_EDGE_LEVEL)
            Imgproc.Canny(
                blurred,
                canny,
                dataDrivenThreshold * CANNY_LOW_RATIO,
                dataDrivenThreshold,
                3,
                true,
            )
            Core.addWeighted(
                gradient,
                SECOND_PASS_GRADIENT_WEIGHT,
                canny,
                1.0 - SECOND_PASS_GRADIENT_WEIGHT,
                0.0,
                response,
            )

            val horizontalSearch = (
                analysis.cols() * SECOND_PASS_SEARCH_RATIO
                ).roundToInt().coerceIn(
                MINIMUM_SECOND_PASS_SEARCH,
                MAXIMUM_SECOND_PASS_SEARCH,
            )
            val verticalSearch = (
                analysis.rows() * SECOND_PASS_SEARCH_RATIO
                ).roundToInt().coerceIn(
                MINIMUM_SECOND_PASS_SEARCH,
                MAXIMUM_SECOND_PASS_SEARCH,
            )
            val left = residualBorderInset(
                response,
                RectifiedSide.LEFT,
                horizontalSearch,
                dataDrivenThreshold,
            )
            val top = residualBorderInset(
                response,
                RectifiedSide.TOP,
                verticalSearch,
                dataDrivenThreshold,
            )
            val right = residualBorderInset(
                response,
                RectifiedSide.RIGHT,
                horizontalSearch,
                dataDrivenThreshold,
            )
            val bottom = residualBorderInset(
                response,
                RectifiedSide.BOTTOM,
                verticalSearch,
                dataDrivenThreshold,
            )
            if (left + top + right + bottom == 0) return corners

            val analysisWidth = max(1.0, analysis.cols() - 1.0)
            val analysisHeight = max(1.0, analysis.rows() - 1.0)
            val preliminaryWidth = max(1.0, preliminary.cols() - 1.0)
            val preliminaryHeight = max(1.0, preliminary.rows() - 1.0)
            val scaleX = preliminaryWidth / analysisWidth
            val scaleY = preliminaryHeight / analysisHeight
            val leftX = left * scaleX
            val topY = top * scaleY
            val rightX = preliminaryWidth - (right * scaleX)
            val bottomY = preliminaryHeight - (bottom * scaleY)
            val retainedArea = ((rightX - leftX) * (bottomY - topY)) /
                max(1.0, preliminaryWidth * preliminaryHeight)
            if (retainedArea < MINIMUM_SECOND_PASS_RETAINED_AREA) return corners

            adjustedDestination.fromArray(
                Point(leftX, topY),
                Point(rightX, topY),
                Point(rightX, bottomY),
                Point(leftX, bottomY),
            )
            Core.perspectiveTransform(
                adjustedDestination,
                mapped,
                inverseHomography,
            )
            val candidate = mapped.toArray().toList()
            val maximumMovement = min(source.cols(), source.rows()) *
                MAXIMUM_SECOND_PASS_MOVEMENT_RATIO
            candidate.takeIf { refined ->
                refined.size == DOCUMENT_CORNER_COUNT &&
                    refined.indices.all { index ->
                        refined[index].x.isFinite() &&
                            refined[index].y.isFinite() &&
                            distance(refined[index], corners[index]) <= maximumMovement
                    } &&
                    isValidPerspectiveGeometry(refined, source.size())
            } ?: corners
        } finally {
            mapped.release()
            adjustedDestination.release()
            inverseHomography.release()
            sourcePoints.release()
            destinationPoints.release()
            thresholdProbe.release()
            response.release()
            canny.release()
            gradient.release()
            absoluteY.release()
            absoluteX.release()
            gradientY.release()
            gradientX.release()
            blurred.release()
            gray.release()
            if (analysis !== preliminary) analysis.release()
            preliminary.release()
        }
    }

    private fun residualBorderInset(
        response: Mat,
        side: RectifiedSide,
        searchDistance: Int,
        supportedLevel: Double,
    ): Int {
        val scores = (0..searchDistance).map { offset ->
            rectifiedLineEvidence(response, side, offset, supportedLevel)
        }
        val bestIndex = scores.indices.maxBy { index -> scores[index].score }
        val best = scores[bestIndex]
        val baseline = scores.first()
        val reliable = bestIndex > 0 &&
            best.continuity >= MINIMUM_SECOND_PASS_CONTINUITY &&
            best.coverage >= MINIMUM_SECOND_PASS_COVERAGE &&
            best.score >= baseline.score + MINIMUM_SECOND_PASS_GAIN
        return if (reliable) bestIndex else 0
    }

    private fun rectifiedLineEvidence(
        response: Mat,
        side: RectifiedSide,
        offset: Int,
        supportedLevel: Double,
    ): RectifiedLineEvidence {
        val horizontal = side == RectifiedSide.TOP || side == RectifiedSide.BOTTOM
        val lineLength = if (horizontal) response.cols() else response.rows()
        val start = (lineLength * SECOND_PASS_SAMPLE_MARGIN).roundToInt()
        val end = (lineLength * (1.0 - SECOND_PASS_SAMPLE_MARGIN)).roundToInt()
        val sampleCount = (end - start).coerceAtLeast(1)
        var total = 0.0
        var supported = 0
        var currentRun = 0
        var longestRun = 0
        for (sample in start until end) {
            val row = when (side) {
                RectifiedSide.TOP -> offset
                RectifiedSide.BOTTOM -> response.rows() - 1 - offset
                RectifiedSide.LEFT,
                RectifiedSide.RIGHT,
                -> sample
            }
            val column = when (side) {
                RectifiedSide.LEFT -> offset
                RectifiedSide.RIGHT -> response.cols() - 1 - offset
                RectifiedSide.TOP,
                RectifiedSide.BOTTOM,
                -> sample
            }
            val value = response.get(row, column)?.firstOrNull() ?: 0.0
            total += value / 255.0
            if (value >= supportedLevel) {
                supported += 1
                currentRun += 1
                longestRun = max(longestRun, currentRun)
            } else {
                currentRun = 0
            }
        }
        val coverage = supported.toDouble() / sampleCount
        val continuity = longestRun.toDouble() / sampleCount
        return RectifiedLineEvidence(
            score = ((total / sampleCount) * SECOND_PASS_STRENGTH_WEIGHT) +
                (coverage * SECOND_PASS_COVERAGE_WEIGHT) +
                (continuity * SECOND_PASS_CONTINUITY_WEIGHT),
            coverage = coverage,
            continuity = continuity,
        )
    }

    private fun padPaperBoundary(
        corners: List<Point>,
        imageSize: Size,
    ): List<Point> {
        val center = Point(
            corners.sumOf { point -> point.x } / corners.size,
            corners.sumOf { point -> point.y } / corners.size,
        )
        val averageRadius = corners.map { point -> distance(point, center) }
            .average()
            .coerceAtLeast(1.0)
        val padding = (min(imageSize.width, imageSize.height) * EXPORT_SAFETY_PADDING_RATIO)
            .coerceIn(MINIMUM_EXPORT_SAFETY_PADDING, MAXIMUM_EXPORT_SAFETY_PADDING)
        val candidate = scaleCorners(
            corners,
            center,
            (1.0 + (padding / averageRadius)).coerceAtMost(
                MAXIMUM_EXPORT_PADDING_SCALE,
            ),
            imageSize,
        )
        return candidate.takeIf { isValidPerspectiveGeometry(it, imageSize) } ?: corners
    }

    private fun isValidPerspectiveGeometry(
        corners: List<Point>,
        imageSize: Size,
    ): Boolean {
        if (
            corners.size != DOCUMENT_CORNER_COUNT ||
            !hasUsableGeometry(corners, imageSize) ||
            !isConvexQuadrilateral(corners)
        ) {
            return false
        }
        val areaRatio = quadrilateralArea(corners) /
            max(1.0, imageSize.width * imageSize.height)
        if (areaRatio < MINIMUM_PERSPECTIVE_AREA_RATIO) return false
        val sideLengths = corners.indices.map { index ->
            distance(corners[index], corners[(index + 1) % corners.size])
        }
        val oppositeWidthRatio = min(sideLengths[0], sideLengths[2]) /
            max(sideLengths[0], sideLengths[2])
        val oppositeHeightRatio = min(sideLengths[1], sideLengths[3]) /
            max(sideLengths[1], sideLengths[3])
        return oppositeWidthRatio >= MINIMUM_OPPOSITE_SIDE_RATIO &&
            oppositeHeightRatio >= MINIMUM_OPPOSITE_SIDE_RATIO
    }

    private fun quadrilateralArea(corners: List<Point>): Double {
        var twiceArea = 0.0
        for (index in corners.indices) {
            val current = corners[index]
            val next = corners[(index + 1) % corners.size]
            twiceArea += (current.x * next.y) - (next.x * current.y)
        }
        return abs(twiceArea) / 2.0
    }

    private fun isConvexQuadrilateral(corners: List<Point>): Boolean {
        var sign = 0
        for (index in corners.indices) {
            val first = corners[index]
            val second = corners[(index + 1) % corners.size]
            val third = corners[(index + 2) % corners.size]
            val cross = ((second.x - first.x) * (third.y - second.y)) -
                ((second.y - first.y) * (third.x - second.x))
            if (abs(cross) <= MINIMUM_CONTAINMENT_CROSS_PRODUCT) return false
            val currentSign = if (cross > 0.0) 1 else -1
            if (sign == 0) sign = currentSign else if (sign != currentSign) return false
        }
        return true
    }

    private fun refinePerspectiveCorners(
        image: Mat,
        proposedCorners: List<Point>,
        searchRatio: Double = EXPORT_EDGE_SEARCH_RATIO,
        maximumSearch: Int = MAXIMUM_EXPORT_EDGE_SEARCH,
    ): List<Point> {
        val analysis = boundedResize(image, EXPORT_REFINEMENT_MAXIMUM_DIMENSION)
        val gray = Mat()
        val blurred = Mat()
        val gradientX = Mat()
        val gradientY = Mat()
        val absoluteX = Mat()
        val absoluteY = Mat()
        val gradient = Mat()
        val edges = Mat()
        val response = Mat()
        return try {
            Imgproc.cvtColor(analysis, gray, Imgproc.COLOR_BGR2GRAY)
            Imgproc.GaussianBlur(gray, blurred, Size(3.0, 3.0), 0.0)
            Imgproc.Scharr(blurred, gradientX, CvType.CV_16S, 1, 0)
            Imgproc.Scharr(blurred, gradientY, CvType.CV_16S, 0, 1)
            Core.convertScaleAbs(gradientX, absoluteX)
            Core.convertScaleAbs(gradientY, absoluteY)
            Core.addWeighted(absoluteX, 0.5, absoluteY, 0.5, 0.0, gradient)
            Imgproc.Canny(
                blurred,
                edges,
                EXPORT_CANNY_LOW_THRESHOLD,
                EXPORT_CANNY_HIGH_THRESHOLD,
                3,
                true,
            )
            Core.addWeighted(
                gradient,
                EXPORT_GRADIENT_WEIGHT,
                edges,
                EXPORT_CANNY_WEIGHT,
                0.0,
                response,
            )
            Imgproc.GaussianBlur(response, response, Size(3.0, 3.0), 0.0)

            val analysisWidth = max(1.0, analysis.cols() - 1.0)
            val analysisHeight = max(1.0, analysis.rows() - 1.0)
            val imageWidth = max(1.0, image.cols() - 1.0)
            val imageHeight = max(1.0, image.rows() - 1.0)
            val scaleX = analysisWidth / imageWidth
            val scaleY = analysisHeight / imageHeight
            val analysisCorners = proposedCorners.map { point ->
                Point(point.x * scaleX, point.y * scaleY)
            }
            val snapped = snapDocumentEdges(
                corners = analysisCorners,
                gray = gray,
                response = response,
                searchRatio = searchRatio,
                maximumSearch = maximumSearch,
            )
            val coarse = snapped.map { point ->
                Point(
                    (point.x / scaleX).coerceIn(0.0, imageWidth),
                    (point.y / scaleY).coerceIn(0.0, imageHeight),
                )
            }
            if (analysis === image) {
                coarse
            } else {
                refineAtExportResolution(image, coarse)
            }
        } finally {
            response.release()
            edges.release()
            gradient.release()
            absoluteY.release()
            absoluteX.release()
            gradientY.release()
            gradientX.release()
            blurred.release()
            gray.release()
            if (analysis !== image) analysis.release()
        }
    }

    private fun refineAtExportResolution(
        image: Mat,
        proposedCorners: List<Point>,
    ): List<Point> {
        val gray = Mat()
        return try {
            if (image.channels() == 1) {
                image.copyTo(gray)
            } else {
                Imgproc.cvtColor(image, gray, Imgproc.COLOR_BGR2GRAY)
            }
            val center = Point(
                proposedCorners.sumOf { point -> point.x } / proposedCorners.size,
                proposedCorners.sumOf { point -> point.y } / proposedCorners.size,
            )
            val searchRadius = (
                min(image.cols(), image.rows()) * FULL_RESOLUTION_EDGE_SEARCH_RATIO
                ).roundToInt().coerceIn(
                MINIMUM_FULL_RESOLUTION_EDGE_SEARCH,
                MAXIMUM_FULL_RESOLUTION_EDGE_SEARCH,
            )
            val edges = proposedCorners.indices.map { index ->
                snapFullResolutionEdge(
                    start = proposedCorners[index],
                    end = proposedCorners[(index + 1) % proposedCorners.size],
                    center = center,
                    gray = gray,
                    searchRadius = searchRadius,
                )
            }
            val intersections = proposedCorners.indices.map { index ->
                val previous = edges[Math.floorMod(index - 1, edges.size)]
                val current = edges[index]
                lineIntersection(previous, current) ?: proposedCorners[index]
            }.mapIndexed { index, point ->
                if (
                    !point.x.isFinite() ||
                    !point.y.isFinite() ||
                    distance(point, proposedCorners[index]) >
                    searchRadius * MAXIMUM_CORNER_MOVEMENT_MULTIPLIER
                ) {
                    proposedCorners[index]
                } else {
                    Point(
                        point.x.coerceIn(0.0, image.cols() - 1.0),
                        point.y.coerceIn(0.0, image.rows() - 1.0),
                    )
                }
            }
            val subPixel = refineCornerIntersections(gray, intersections)
            if (isValidPerspectiveGeometry(subPixel, image.size())) {
                subPixel
            } else {
                proposedCorners
            }
        } finally {
            gray.release()
        }
    }

    private fun snapFullResolutionEdge(
        start: Point,
        end: Point,
        center: Point,
        gray: Mat,
        searchRadius: Int,
    ): SnappedEdge {
        val padding = searchRadius + FULL_RESOLUTION_ROI_PADDING
        val left = floor(min(start.x, end.x) - padding).toInt().coerceAtLeast(0)
        val top = floor(min(start.y, end.y) - padding).toInt().coerceAtLeast(0)
        val right = ceil(max(start.x, end.x) + padding).toInt()
            .coerceAtMost(gray.cols() - 1)
        val bottom = ceil(max(start.y, end.y) + padding).toInt()
            .coerceAtMost(gray.rows() - 1)
        if (right <= left || bottom <= top) return SnappedEdge(start, end)
        val bounds = Rect(left, top, right - left + 1, bottom - top + 1)
        val region = gray.submat(bounds)
        val blurred = Mat()
        val response = Mat()
        val mean = MatOfDouble()
        val deviation = MatOfDouble()
        return try {
            Imgproc.GaussianBlur(region, blurred, Size(3.0, 3.0), 0.0)
            Core.meanStdDev(blurred, mean, deviation)
            val contrast = deviation.toArray().firstOrNull() ?: 36.0
            val high = (contrast * FULL_RESOLUTION_CANNY_CONTRAST_SCALE)
                .coerceIn(FULL_RESOLUTION_CANNY_MINIMUM, FULL_RESOLUTION_CANNY_MAXIMUM)
            Imgproc.Canny(
                blurred,
                response,
                high * CANNY_LOW_RATIO,
                high,
                3,
                true,
            )
            val local = snapEdge(
                start = Point(start.x - left, start.y - top),
                end = Point(end.x - left, end.y - top),
                center = Point(center.x - left, center.y - top),
                gray = blurred,
                response = response,
                searchRadius = searchRadius.coerceAtMost(
                    max(1, min(region.cols(), region.rows()) / 3),
                ),
            )
            SnappedEdge(
                start = Point(local.start.x + left, local.start.y + top),
                end = Point(local.end.x + left, local.end.y + top),
            )
        } finally {
            deviation.release()
            mean.release()
            response.release()
            blurred.release()
            region.release()
        }
    }

    private fun refineCornerIntersections(
        gray: Mat,
        intersections: List<Point>,
    ): List<Point> {
        if (intersections.any { point ->
                point.x < FULL_RESOLUTION_SUBPIXEL_MARGIN ||
                    point.y < FULL_RESOLUTION_SUBPIXEL_MARGIN ||
                    point.x >= gray.cols() - FULL_RESOLUTION_SUBPIXEL_MARGIN ||
                    point.y >= gray.rows() - FULL_RESOLUTION_SUBPIXEL_MARGIN
            }
        ) {
            return intersections
        }
        val points = MatOfPoint2f(*intersections.toTypedArray())
        return try {
            Imgproc.cornerSubPix(
                gray,
                points,
                Size(FULL_RESOLUTION_SUBPIXEL_WINDOW, FULL_RESOLUTION_SUBPIXEL_WINDOW),
                Size(-1.0, -1.0),
                TermCriteria(
                    TermCriteria.EPS + TermCriteria.COUNT,
                    FULL_RESOLUTION_SUBPIXEL_ITERATIONS,
                    FULL_RESOLUTION_SUBPIXEL_EPSILON,
                ),
            )
            points.toArray().mapIndexed { index, point ->
                point.takeIf {
                    distance(it, intersections[index]) <=
                        MAXIMUM_FULL_RESOLUTION_SUBPIXEL_MOVEMENT
                } ?: intersections[index]
            }
        } finally {
            points.release()
        }
    }

    private fun snapDocumentEdges(
        corners: List<Point>,
        gray: Mat,
        response: Mat,
        searchRatio: Double,
        maximumSearch: Int,
    ): List<Point> {
        val center = Point(
            corners.sumOf { point -> point.x } / corners.size,
            corners.sumOf { point -> point.y } / corners.size,
        )
        val searchRadius = (
            min(response.cols(), response.rows()) * searchRatio
            ).roundToInt().coerceIn(
            MINIMUM_EXPORT_EDGE_SEARCH,
            maximumSearch,
        )
        val snappedEdges = corners.indices.map { index ->
            snapEdge(
                start = corners[index],
                end = corners[(index + 1) % corners.size],
                center = center,
                gray = gray,
                response = response,
                searchRadius = searchRadius,
            )
        }
        val intersections = corners.indices.map { index ->
            val previous = snappedEdges[Math.floorMod(index - 1, snappedEdges.size)]
            val current = snappedEdges[index]
            lineIntersection(previous, current) ?: corners[index]
        }
        val maximumCornerMovement = searchRadius * MAXIMUM_CORNER_MOVEMENT_MULTIPLIER
        val bounded = intersections.mapIndexed { index, point ->
            val original = corners[index]
            if (
                !point.x.isFinite() ||
                !point.y.isFinite() ||
                distance(point, original) > maximumCornerMovement
            ) {
                original
            } else {
                Point(
                    point.x.coerceIn(0.0, response.cols() - 1.0),
                    point.y.coerceIn(0.0, response.rows() - 1.0),
                )
            }
        }
        return if (
            hasUsableGeometry(bounded, response.size()) &&
            isConvexQuadrilateral(bounded)
        ) {
            bounded
        } else {
            corners
        }
    }

    private fun snapEdge(
        start: Point,
        end: Point,
        center: Point,
        gray: Mat,
        response: Mat,
        searchRadius: Int,
    ): SnappedEdge {
        val dx = end.x - start.x
        val dy = end.y - start.y
        val length = hypot(dx, dy).coerceAtLeast(1.0)
        val midpoint = Point((start.x + end.x) / 2.0, (start.y + end.y) / 2.0)
        var normalX = -dy / length
        var normalY = dx / length
        val centerToMidpointX = midpoint.x - center.x
        val centerToMidpointY = midpoint.y - center.y
        if ((normalX * centerToMidpointX) + (normalY * centerToMidpointY) < 0.0) {
            normalX = -normalX
            normalY = -normalY
        }
        val offsets = (-searchRadius..searchRadius).toList()
        val evidence = offsets.map { offset ->
            edgeEvidence(
                start = start,
                end = end,
                normalX = normalX,
                normalY = normalY,
                offset = offset.toDouble(),
                gray = gray,
                response = response,
            )
        }
        val adjustedScores = evidence.mapIndexed { index, value ->
            val offset = offsets[index]
            val distancePenalty = (
                abs(offset).toDouble() / searchRadius.coerceAtLeast(1)
                ) * EXPORT_EDGE_DISTANCE_PENALTY
            value.score - distancePenalty
        }
        val bestIndex = adjustedScores.indices.maxBy { index -> adjustedScores[index] }
        val bestOffset = offsets[bestIndex]
        val initialIndex = searchRadius
        val initialEvidence = evidence[initialIndex]
        val bestEvidence = evidence[bestIndex]
        val movingOutward = bestOffset > 0
        val hasPaperBoundaryEvidence =
            bestEvidence.paperPolarity >= MINIMUM_EXPORT_PAPER_POLARITY ||
                (
                    !movingOutward &&
                    bestEvidence.coverage >= HIGH_EXPORT_EDGE_COVERAGE &&
                        bestEvidence.score >= HIGH_EXPORT_EDGE_SUPPORT
                    )
        val hasReliableImprovement =
            bestEvidence.score >= MINIMUM_EXPORT_EDGE_SUPPORT &&
            hasPaperBoundaryEvidence &&
            (
                bestIndex == initialIndex ||
                    bestEvidence.score >= initialEvidence.score + MINIMUM_EXPORT_EDGE_GAIN
                )
        val snappedOffset = if (hasReliableImprovement) {
            subPixelOffset(offsets, evidence.map { value -> value.score }, bestIndex)
        } else {
            0.0
        }
        val fitted = if (hasReliableImprovement) {
            fitEdgeLine(
                start = start,
                end = end,
                normalX = normalX,
                normalY = normalY,
                baseOffset = snappedOffset,
                response = response,
            )
        } else {
            null
        }
        val fittedStart = fitted?.start ?: Point(
            start.x + (normalX * snappedOffset),
            start.y + (normalY * snappedOffset),
        )
        val fittedEnd = fitted?.end ?: Point(
            end.x + (normalX * snappedOffset),
            end.y + (normalY * snappedOffset),
        )
        return SnappedEdge(
            start = fittedStart,
            end = fittedEnd,
        )
    }

    private fun edgeEvidence(
        start: Point,
        end: Point,
        normalX: Double,
        normalY: Double,
        offset: Double,
        gray: Mat,
        response: Mat,
    ): EdgeEvidence {
        val length = distance(start, end)
        val sampleCount = (length / EXPORT_EDGE_SAMPLE_SPACING).roundToInt()
            .coerceIn(MINIMUM_EXPORT_EDGE_SAMPLES, MAXIMUM_EXPORT_EDGE_SAMPLES)
        var total = 0.0
        var supported = 0
        var polarityTotal = 0.0
        var polaritySamples = 0
        var reversePolarityTotal = 0.0
        var valid = 0
        for (sample in 0 until sampleCount) {
            val progress = EXPORT_EDGE_SAMPLE_MARGIN +
                ((1.0 - (EXPORT_EDGE_SAMPLE_MARGIN * 2.0)) *
                    sample / max(1, sampleCount - 1).toDouble())
            val x = (
                start.x + ((end.x - start.x) * progress) + (normalX * offset)
                ).roundToInt()
            val y = (
                start.y + ((end.y - start.y) * progress) + (normalY * offset)
                ).roundToInt()
            if (x !in 0 until response.cols() || y !in 0 until response.rows()) continue
            val value = response.get(y, x)?.firstOrNull() ?: continue
            total += value
            if (value >= EXPORT_EDGE_SUPPORTED_VALUE) supported += 1
            val insideX = (x - (normalX * EXPORT_POLARITY_SAMPLE_DISTANCE)).roundToInt()
            val insideY = (y - (normalY * EXPORT_POLARITY_SAMPLE_DISTANCE)).roundToInt()
            val outsideX = (x + (normalX * EXPORT_POLARITY_SAMPLE_DISTANCE)).roundToInt()
            val outsideY = (y + (normalY * EXPORT_POLARITY_SAMPLE_DISTANCE)).roundToInt()
            if (
                insideX in 0 until gray.cols() &&
                insideY in 0 until gray.rows() &&
                outsideX in 0 until gray.cols() &&
                outsideY in 0 until gray.rows()
            ) {
                val inside = gray.get(insideY, insideX)?.firstOrNull()
                val outside = gray.get(outsideY, outsideX)?.firstOrNull()
                if (inside != null && outside != null) {
                    val difference = (inside - outside) / EXPORT_POLARITY_NORMALIZER
                    polarityTotal += difference.coerceIn(0.0, 1.0)
                    reversePolarityTotal += (-difference).coerceIn(0.0, 1.0)
                    polaritySamples += 1
                }
            }
            valid += 1
        }
        if (valid == 0) return EdgeEvidence.empty
        val average = (total / valid) / 255.0
        val coverage = supported.toDouble() / valid
        val polarity = if (polaritySamples == 0) {
            0.0
        } else {
            polarityTotal / polaritySamples
        }
        val reversePolarity = if (polaritySamples == 0) {
            0.0
        } else {
            reversePolarityTotal / polaritySamples
        }
        return EdgeEvidence(
            score = (
                (average * EXPORT_EDGE_AVERAGE_WEIGHT) +
                    (coverage * EXPORT_EDGE_COVERAGE_WEIGHT) +
                    (polarity * EXPORT_EDGE_POLARITY_WEIGHT) -
                    (reversePolarity * EXPORT_REVERSE_POLARITY_PENALTY)
                ).coerceIn(0.0, 1.0),
            coverage = coverage,
            paperPolarity = polarity,
        )
    }

    private fun fitEdgeLine(
        start: Point,
        end: Point,
        normalX: Double,
        normalY: Double,
        baseOffset: Double,
        response: Mat,
    ): SnappedEdge? {
        val length = distance(start, end)
        val sampleCount = (length / EXPORT_EDGE_FIT_SAMPLE_SPACING).roundToInt()
            .coerceIn(MINIMUM_EXPORT_EDGE_FIT_SAMPLES, MAXIMUM_EXPORT_EDGE_FIT_SAMPLES)
        val samples = mutableListOf<EdgeSample>()
        for (sample in 0 until sampleCount) {
            val progress = EXPORT_EDGE_SAMPLE_MARGIN +
                ((1.0 - (EXPORT_EDGE_SAMPLE_MARGIN * 2.0)) *
                    sample / max(1, sampleCount - 1).toDouble())
            val baseX = start.x + ((end.x - start.x) * progress)
            val baseY = start.y + ((end.y - start.y) * progress)
            var bestOffset = baseOffset
            var bestStrength = 0.0
            for (localOffset in -EXPORT_LOCAL_EDGE_FIT_RADIUS..EXPORT_LOCAL_EDGE_FIT_RADIUS) {
                val offset = baseOffset + localOffset
                val strength = responseAt(
                    response,
                    baseX + (normalX * offset),
                    baseY + (normalY * offset),
                )
                if (strength > bestStrength) {
                    bestStrength = strength
                    bestOffset = offset
                }
            }
            if (bestStrength < MINIMUM_EXPORT_EDGE_FIT_VALUE) continue
            val left = responseAt(
                response,
                baseX + (normalX * (bestOffset - 1.0)),
                baseY + (normalY * (bestOffset - 1.0)),
            )
            val right = responseAt(
                response,
                baseX + (normalX * (bestOffset + 1.0)),
                baseY + (normalY * (bestOffset + 1.0)),
            )
            val denominator = left - (2.0 * bestStrength) + right
            val subPixel = if (abs(denominator) <= MINIMUM_PARABOLIC_DENOMINATOR) {
                0.0
            } else {
                (0.5 * (left - right) / denominator).coerceIn(-0.5, 0.5)
            }
            val refinedOffset = bestOffset + subPixel
            samples.add(
                EdgeSample(
                    point = Point(
                        baseX + (normalX * refinedOffset),
                        baseY + (normalY * refinedOffset),
                    ),
                    offset = refinedOffset,
                ),
            )
        }
        if (samples.size < MINIMUM_EXPORT_EDGE_FIT_SAMPLES) return null
        val medianOffset = median(samples.map { sample -> sample.offset })
        val deviation = median(samples.map { value -> abs(value.offset - medianOffset) })
        val tolerance = max(MINIMUM_EXPORT_EDGE_FIT_TOLERANCE, deviation * EXPORT_MAD_MULTIPLIER)
        val inliers = samples.filter { value -> abs(value.offset - medianOffset) <= tolerance }
        if (
            inliers.size < MINIMUM_EXPORT_EDGE_FIT_SAMPLES ||
            inliers.size.toDouble() / sampleCount < MINIMUM_EXPORT_EDGE_FIT_COVERAGE
        ) {
            return null
        }
        val meanX = inliers.sumOf { value -> value.point.x } / inliers.size
        val meanY = inliers.sumOf { value -> value.point.y } / inliers.size
        var covarianceX = 0.0
        var covarianceY = 0.0
        var covarianceXY = 0.0
        for (sample in inliers) {
            val centeredX = sample.point.x - meanX
            val centeredY = sample.point.y - meanY
            covarianceX += centeredX * centeredX
            covarianceY += centeredY * centeredY
            covarianceXY += centeredX * centeredY
        }
        val angle = 0.5 * atan2(2.0 * covarianceXY, covarianceX - covarianceY)
        var directionX = cos(angle)
        var directionY = sin(angle)
        if ((directionX * (end.x - start.x)) + (directionY * (end.y - start.y)) < 0.0) {
            directionX = -directionX
            directionY = -directionY
        }
        val halfLength = length / 2.0
        return SnappedEdge(
            start = Point(meanX - (directionX * halfLength), meanY - (directionY * halfLength)),
            end = Point(meanX + (directionX * halfLength), meanY + (directionY * halfLength)),
        )
    }

    private fun responseAt(response: Mat, x: Double, y: Double): Double {
        val column = x.roundToInt()
        val row = y.roundToInt()
        if (column !in 0 until response.cols() || row !in 0 until response.rows()) return 0.0
        return response.get(row, column)?.firstOrNull() ?: 0.0
    }

    private fun median(values: List<Double>): Double {
        if (values.isEmpty()) return 0.0
        val ordered = values.sorted()
        val middle = ordered.size / 2
        return if (ordered.size % 2 == 0) {
            (ordered[middle - 1] + ordered[middle]) / 2.0
        } else {
            ordered[middle]
        }
    }

    private fun subPixelOffset(
        offsets: List<Int>,
        scores: List<Double>,
        bestIndex: Int,
    ): Double {
        if (bestIndex == 0 || bestIndex == scores.lastIndex) {
            return offsets[bestIndex].toDouble()
        }
        val left = scores[bestIndex - 1]
        val center = scores[bestIndex]
        val right = scores[bestIndex + 1]
        val denominator = left - (2.0 * center) + right
        val adjustment = if (abs(denominator) <= MINIMUM_PARABOLIC_DENOMINATOR) {
            0.0
        } else {
            (0.5 * (left - right) / denominator).coerceIn(-0.5, 0.5)
        }
        return offsets[bestIndex] + adjustment
    }

    private fun lineIntersection(first: SnappedEdge, second: SnappedEdge): Point? {
        val x1 = first.start.x
        val y1 = first.start.y
        val x2 = first.end.x
        val y2 = first.end.y
        val x3 = second.start.x
        val y3 = second.start.y
        val x4 = second.end.x
        val y4 = second.end.y
        val denominator = ((x1 - x2) * (y3 - y4)) -
            ((y1 - y2) * (x3 - x4))
        if (abs(denominator) <= MINIMUM_LINE_INTERSECTION_DENOMINATOR) return null
        val firstCross = (x1 * y2) - (y1 * x2)
        val secondCross = (x3 * y4) - (y3 * x4)
        return Point(
            ((firstCross * (x3 - x4)) - ((x1 - x2) * secondCross)) / denominator,
            ((firstCross * (y3 - y4)) - ((y1 - y2) * secondCross)) / denominator,
        )
    }

    private fun detectDocument(
        gray: Mat,
        tuning: DocumentDetectionTuning = PRODUCTION_DETECTION_TUNING,
        color: Mat? = null,
        collectDiagnostics: Boolean = false,
        temporalContext: String? = null,
        trackingFrame: GeometryTrackingFrame? = null,
    ): DetectionAnalysis {
        val result = geometryDetector.detect(
            gray,
            color,
            tuning,
            collectDebugArtifacts = collectDiagnostics,
            temporalContext = temporalContext,
            trackingFrame = trackingFrame,
        )
        val width = max(1.0, result.imageSize.width - 1.0)
        val height = max(1.0, result.imageSize.height - 1.0)
        val selected = result.selected?.let { candidate ->
            DetectionCandidate(
                corners = candidate.corners.map { point ->
                    Point(
                        (point.x / width).coerceIn(0.0, 1.0),
                        (point.y / height).coerceIn(0.0, 1.0),
                    )
                },
                confidence = candidate.score,
                score = candidate.score,
                textDensity = candidate.textDensity,
                paperProbability = candidate.paperProbability,
                marginQuietness = candidate.marginQuietness,
                fallback = false,
            )
        }
        val diagnostics = if (collectDiagnostics) {
            result.candidates.map { candidate ->
                CandidateDiagnostic(
                    score = candidate.score,
                    textDensity = candidate.textDensity,
                    paperProbability = candidate.paperProbability,
                    marginQuietness = candidate.marginQuietness,
                    temporalStability = candidate.temporalStability,
                    borderConfidence = (
                        candidate.contourCompleteness + candidate.borderContinuity
                        ) / 2.0,
                    edgeDensity = candidate.edgeStrength,
                    rectangularity = candidate.rectangularity,
                    aspectRatioScore = candidate.aspectRatioScore,
                    areaRatio = candidate.areaRatio,
                    fallback = false,
                    rejectionReason = candidate.rejectionReason,
                    confidences = candidate.confidences,
                )
            }
        } else {
            emptyList()
        }
        return DetectionAnalysis(
            selected = selected,
            diagnostics = diagnostics,
            debugArtifacts = result.debugArtifacts,
            confidences = result.confidences,
        )
    }

    private fun collectContours(
        source: Mat,
        retrievalMode: Int,
        destination: MutableList<MatOfPoint>,
    ) {
        val input = source.clone()
        val hierarchy = Mat()
        try {
            Imgproc.findContours(
                input,
                destination,
                hierarchy,
                retrievalMode,
                Imgproc.CHAIN_APPROX_SIMPLE,
            )
        } finally {
            hierarchy.release()
            input.release()
        }
    }

    private fun createDetectionColorMask(
        color: Mat?,
        destination: Mat,
        size: Size,
    ) {
        if (color == null || color.empty() || color.channels() < 3) {
            destination.create(size, CvType.CV_8UC1)
            destination.setTo(Scalar.all(0.0))
            return
        }
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        val opened = Mat()
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(DETECTION_COLOR_KERNEL, DETECTION_COLOR_KERNEL),
        )
        try {
            Imgproc.cvtColor(color, hsv, Imgproc.COLOR_BGR2HSV)
            Core.split(hsv, channels)
            val adaptiveThreshold = Imgproc.threshold(
                channels[1],
                destination,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
            if (adaptiveThreshold < MINIMUM_DETECTION_COLOR_SATURATION) {
                Imgproc.threshold(
                    channels[1],
                    destination,
                    MINIMUM_DETECTION_COLOR_SATURATION,
                    255.0,
                    Imgproc.THRESH_BINARY,
                )
            }
            Imgproc.morphologyEx(
                destination,
                opened,
                Imgproc.MORPH_OPEN,
                kernel,
            )
            opened.copyTo(destination)
        } finally {
            kernel.release()
            opened.release()
            channels.forEach(Mat::release)
            hsv.release()
        }
    }

    private fun createAdaptiveColorPaperMask(
        color: Mat?,
        destination: Mat,
        size: Size,
    ) {
        destination.create(size, CvType.CV_8UC1)
        if (color == null || color.empty() || color.channels() < 3) {
            destination.setTo(Scalar.all(255.0))
            return
        }
        val analysis = if (color.size() == size) {
            color
        } else {
            Mat().also { resized ->
                Imgproc.resize(color, resized, size, 0.0, 0.0, Imgproc.INTER_AREA)
            }
        }
        val hsv = Mat()
        val channels = mutableListOf<Mat>()
        val lowSaturation = Mat()
        val brightSurface = Mat()
        val supportedBrightness = Mat()
        val paperCue = Mat()
        val supportKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(COLOR_PAPER_SUPPORT_KERNEL, COLOR_PAPER_SUPPORT_KERNEL),
        )
        try {
            Imgproc.cvtColor(analysis, hsv, Imgproc.COLOR_BGR2HSV)
            Core.split(hsv, channels)
            Imgproc.threshold(
                channels[1],
                lowSaturation,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY_INV + Imgproc.THRESH_OTSU,
            )
            Imgproc.threshold(
                channels[2],
                brightSurface,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
            Imgproc.morphologyEx(
                brightSurface,
                supportedBrightness,
                Imgproc.MORPH_CLOSE,
                supportKernel,
                Point(-1.0, -1.0),
                2,
            )
            Core.bitwise_or(lowSaturation, supportedBrightness, paperCue)
            Imgproc.morphologyEx(
                paperCue,
                destination,
                Imgproc.MORPH_CLOSE,
                supportKernel,
                Point(-1.0, -1.0),
                2,
            )
        } finally {
            supportKernel.release()
            paperCue.release()
            supportedBrightness.release()
            brightSurface.release()
            lowSaturation.release()
            channels.forEach(Mat::release)
            hsv.release()
            if (analysis !== color) analysis.release()
        }
    }

    private fun refineLiveDetection(
        candidate: DetectionCandidate,
        luminance: Mat,
        edgeResponse: Mat,
    ): DetectionCandidate {
        val width = max(1.0, luminance.cols() - 1.0)
        val height = max(1.0, luminance.rows() - 1.0)
        val proposed = candidate.corners.map { point ->
            Point(point.x * width, point.y * height)
        }
        val refined = snapDocumentEdges(
            corners = proposed,
            gray = luminance,
            response = edgeResponse,
            searchRatio = LIVE_EDGE_SEARCH_RATIO,
            maximumSearch = MAXIMUM_LIVE_EDGE_SEARCH,
        )
        return candidate.copy(
            corners = refined.map { point ->
                Point(
                    (point.x / width).coerceIn(0.0, 1.0),
                    (point.y / height).coerceIn(0.0, 1.0),
                )
            },
        )
    }

    private fun quadrilateral(contour: MatOfPoint): Array<Point>? {
        val curve = MatOfPoint2f(*contour.toArray())
        return try {
            approximateQuadrilateral(curve)?.let { return it }
            val hullIndices = MatOfInt()
            val hullCurve = try {
                Imgproc.convexHull(contour, hullIndices)
                val contourPoints = contour.toArray()
                val hullPoints = hullIndices.toArray()
                    .map { index -> contourPoints[index] }
                    .toTypedArray()
                if (hullPoints.size < DOCUMENT_CORNER_COUNT) {
                    return null
                }
                MatOfPoint2f(*hullPoints)
            } finally {
                hullIndices.release()
            }
            try {
                approximateQuadrilateral(hullCurve)?.let { return it }
                val rectangle = Imgproc.minAreaRect(hullCurve)
                val rectangleArea = rectangle.size.area()
                val contourArea = abs(Imgproc.contourArea(contour))
                if (
                    rectangleArea <= 0.0 ||
                    contourArea / rectangleArea < MINIMUM_RECTANGULAR_FILL
                ) {
                    return null
                }
                Array(DOCUMENT_CORNER_COUNT) { Point() }.also(rectangle::points)
            } finally {
                hullCurve.release()
            }
        } finally {
            curve.release()
        }
    }

    private fun approximateQuadrilateral(curve: MatOfPoint2f): Array<Point>? {
        val perimeter = Imgproc.arcLength(curve, true)
        for (ratio in APPROXIMATION_RATIOS) {
            val polygon = MatOfPoint2f()
            try {
                Imgproc.approxPolyDP(curve, polygon, perimeter * ratio, true)
                if (polygon.total() != DOCUMENT_CORNER_COUNT.toLong()) continue
                val points = polygon.toArray()
                val convex = MatOfPoint(*points)
                val isConvex = try {
                    Imgproc.isContourConvex(convex)
                } finally {
                    convex.release()
                }
                if (isConvex) return points
            } finally {
                polygon.release()
            }
        }
        return null
    }

    private fun lineBasedPageQuadrilateral(edgeMap: Mat): List<Point>? {
        val lines = Mat()
        try {
            val minimumDimension = min(edgeMap.cols(), edgeMap.rows()).toDouble()
            Imgproc.HoughLinesP(
                edgeMap,
                lines,
                1.0,
                Math.PI / 180.0,
                HOUGH_LINE_THRESHOLD,
                minimumDimension * MINIMUM_HOUGH_LINE_LENGTH_RATIO,
                minimumDimension * MAXIMUM_HOUGH_LINE_GAP_RATIO,
            )
            val segments = buildList {
                for (row in 0 until lines.rows()) {
                    val values = lines.get(row, 0) ?: continue
                    if (values.size < 4) continue
                    val start = Point(values[0], values[1])
                    val end = Point(values[2], values[3])
                    val length = distance(start, end)
                    if (length < minimumDimension * MINIMUM_HOUGH_LINE_LENGTH_RATIO) {
                        continue
                    }
                    var angle = atan2(end.y - start.y, end.x - start.x)
                    if (angle < 0.0) angle += Math.PI
                    add(DetectedLine(start, end, angle, length))
                }
            }
            if (segments.size < MINIMUM_HOUGH_SEGMENT_COUNT) return null
            val histogram = DoubleArray(HOUGH_ANGLE_BIN_COUNT)
            segments.forEach { segment ->
                val bin = ((segment.angle / Math.PI) * HOUGH_ANGLE_BIN_COUNT)
                    .toInt().coerceIn(0, HOUGH_ANGLE_BIN_COUNT - 1)
                histogram[bin] += segment.length
            }
            val primaryBin = histogram.indices.maxBy { index -> histogram[index] }
            val primaryAngle = ((primaryBin + 0.5) / HOUGH_ANGLE_BIN_COUNT) * Math.PI
            val secondaryBin = histogram.indices
                .filter { index ->
                    val angle = ((index + 0.5) / HOUGH_ANGLE_BIN_COUNT) * Math.PI
                    abs(orientationDistance(angle, primaryAngle) - (Math.PI / 2.0)) <=
                        HOUGH_PERPENDICULAR_TOLERANCE
                }
                .maxByOrNull { index -> histogram[index] }
                ?: return null
            if (histogram[secondaryBin] <= 0.0) return null
            val secondaryAngle = ((secondaryBin + 0.5) / HOUGH_ANGLE_BIN_COUNT) *
                Math.PI
            val firstFamily = segments.filter { segment ->
                orientationDistance(segment.angle, primaryAngle) <=
                    HOUGH_FAMILY_TOLERANCE
            }
            val secondFamily = segments.filter { segment ->
                orientationDistance(segment.angle, secondaryAngle) <=
                    HOUGH_FAMILY_TOLERANCE
            }
            val firstBounds = outerLinePair(
                firstFamily,
                primaryAngle,
                edgeMap.size(),
            ) ?: return null
            val secondBounds = outerLinePair(
                secondFamily,
                secondaryAngle,
                edgeMap.size(),
            ) ?: return null
            val intersections = listOfNotNull(
                lineIntersection(firstBounds.first.asEdge(), secondBounds.first.asEdge()),
                lineIntersection(firstBounds.first.asEdge(), secondBounds.second.asEdge()),
                lineIntersection(firstBounds.second.asEdge(), secondBounds.second.asEdge()),
                lineIntersection(firstBounds.second.asEdge(), secondBounds.first.asEdge()),
            )
            if (intersections.size != DOCUMENT_CORNER_COUNT) return null
            val framePadding = minimumDimension * HOUGH_FRAME_PADDING_RATIO
            if (intersections.any { point ->
                    !point.x.isFinite() || !point.y.isFinite() ||
                        point.x !in -framePadding..(edgeMap.cols() - 1.0 + framePadding) ||
                        point.y !in -framePadding..(edgeMap.rows() - 1.0 + framePadding)
                }
            ) {
                return null
            }
            val ordered = orderedCorners(intersections.toTypedArray()).map { point ->
                Point(
                    point.x.coerceIn(0.0, edgeMap.cols() - 1.0),
                    point.y.coerceIn(0.0, edgeMap.rows() - 1.0),
                )
            }
            return ordered.takeIf {
                isValidPerspectiveGeometry(it, edgeMap.size())
            }
        } finally {
            lines.release()
        }
    }

    private fun outerLinePair(
        segments: List<DetectedLine>,
        familyAngle: Double,
        imageSize: Size,
    ): Pair<DetectedLine, DetectedLine>? {
        if (segments.size < MINIMUM_HOUGH_FAMILY_SIZE) return null
        val referenceNormalX = -sin(familyAngle)
        val referenceNormalY = cos(familyAngle)
        val center = Point(imageSize.width / 2.0, imageSize.height / 2.0)
        val positioned = segments.map { segment ->
            val dx = segment.end.x - segment.start.x
            val dy = segment.end.y - segment.start.y
            val length = segment.length.coerceAtLeast(1.0)
            var a = -dy / length
            var b = dx / length
            if ((a * referenceNormalX) + (b * referenceNormalY) < 0.0) {
                a = -a
                b = -b
            }
            val c = -((a * segment.start.x) + (b * segment.start.y))
            PositionedLine(segment, (a * center.x) + (b * center.y) + c)
        }.sortedBy(PositionedLine::position)
        val first = positioned.first()
        val last = positioned.last()
        val minimumSeparation = min(imageSize.width, imageSize.height) *
            MINIMUM_HOUGH_BOUNDARY_SEPARATION
        if (last.position - first.position < minimumSeparation) return null
        return first.line to last.line
    }

    private fun orientationDistance(first: Double, second: Double): Double {
        val difference = abs(first - second)
        return min(difference, Math.PI - difference)
    }

    private fun pageLikeQuadrilaterals(
        contours: List<MatOfPoint>,
        imageSize: Size,
        imageArea: Double,
    ): List<List<Point>> {
        return contours.mapNotNull { contour ->
            val points = relaxedQuadrilateral(contour) ?: return@mapNotNull null
            val ordered = orderedCorners(points)
            if (!isValidPerspectiveGeometry(ordered, imageSize)) return@mapNotNull null
            val polygon = MatOfPoint(*ordered.toTypedArray())
            try {
                val areaRatio = abs(Imgproc.contourArea(polygon)) / imageArea
                ordered.takeIf {
                    areaRatio in MINIMUM_FALLBACK_AREA_RATIO..MAXIMUM_FALLBACK_AREA_RATIO
                }?.let { corners ->
                    val center = Point(
                        corners.sumOf { point -> point.x } / corners.size,
                        corners.sumOf { point -> point.y } / corners.size,
                    )
                    val normalizedDistance = hypot(
                        (center.x - (imageSize.width / 2.0)) /
                            max(1.0, imageSize.width / 2.0),
                        (center.y - (imageSize.height / 2.0)) /
                            max(1.0, imageSize.height / 2.0),
                    ) / kotlin.math.sqrt(2.0)
                    val proposalQuality =
                        (areaPlausibility(areaRatio) * 0.62) +
                            ((1.0 - normalizedDistance).coerceIn(0.0, 1.0) * 0.38)
                    proposalQuality to corners
                }
            } finally {
                polygon.release()
            }
        }.sortedByDescending { candidate -> candidate.first }
            .take(MAXIMUM_FALLBACK_QUADRILATERALS)
            .map { candidate -> candidate.second }
    }

    private fun relaxedQuadrilateral(contour: MatOfPoint): Array<Point>? {
        quadrilateral(contour)?.let { return it }
        val curve = MatOfPoint2f(*contour.toArray())
        return try {
            if (curve.total() < DOCUMENT_CORNER_COUNT) return null
            val rectangle = Imgproc.minAreaRect(curve)
            val rectangleArea = rectangle.size.area()
            if (rectangleArea <= 0.0) return null
            val fill = abs(Imgproc.contourArea(contour)) / rectangleArea
            if (fill < MINIMUM_RELAXED_RECTANGULAR_FILL) return null
            Array(DOCUMENT_CORNER_COUNT) { Point() }.also(rectangle::points)
        } finally {
            curve.release()
        }
    }

    private fun regionFromHint(values: List<Double>, imageSize: Size): Rect? {
        if (values.any { value -> !value.isFinite() || value !in 0.0..1.0 }) {
            return null
        }
        val xs = values.filterIndexed { index, _ -> index % 2 == 0 }
        val ys = values.filterIndexed { index, _ -> index % 2 == 1 }
        val minimumX = xs.min()
        val maximumX = xs.max()
        val minimumY = ys.min()
        val maximumY = ys.max()
        val horizontalPadding = max(
            MINIMUM_ROI_PADDING,
            (maximumX - minimumX) * ROI_PADDING_RATIO,
        )
        val verticalPadding = max(
            MINIMUM_ROI_PADDING,
            (maximumY - minimumY) * ROI_PADDING_RATIO,
        )
        val left = ((minimumX - horizontalPadding).coerceAtLeast(0.0) *
            imageSize.width).roundToInt()
        val top = ((minimumY - verticalPadding).coerceAtLeast(0.0) *
            imageSize.height).roundToInt()
        val right = ceil(
            (maximumX + horizontalPadding).coerceAtMost(1.0) * imageSize.width,
        ).toInt()
        val bottom = ceil(
            (maximumY + verticalPadding).coerceAtMost(1.0) * imageSize.height,
        ).toInt()
        val width = (right - left).coerceAtMost(imageSize.width.toInt() - left)
        val height = (bottom - top).coerceAtMost(imageSize.height.toInt() - top)
        if (width < MINIMUM_ROI_DIMENSION || height < MINIMUM_ROI_DIMENSION) {
            return null
        }
        return Rect(left, top, width, height)
    }

    private fun mapCandidateToFrame(
        candidate: DetectionCandidate,
        region: Rect,
        imageSize: Size,
    ): DetectionCandidate {
        val frameWidth = max(1.0, imageSize.width - 1.0)
        val frameHeight = max(1.0, imageSize.height - 1.0)
        val regionWidth = max(1.0, region.width - 1.0)
        val regionHeight = max(1.0, region.height - 1.0)
        return candidate.copy(
            corners = candidate.corners.map { point ->
                Point(
                    (region.x + (point.x * regionWidth)) / frameWidth,
                    (region.y + (point.y * regionHeight)) / frameHeight,
                )
            },
        )
    }

    private fun orderedCorners(points: Array<Point>): List<Point> {
        require(points.size == DOCUMENT_CORNER_COUNT)
        val topLeft = points.minBy { point -> point.x + point.y }
        val bottomRight = points.maxBy { point -> point.x + point.y }
        val topRight = points.maxBy { point -> point.x - point.y }
        val bottomLeft = points.minBy { point -> point.x - point.y }
        val axisOrdered = listOf(topLeft, topRight, bottomRight, bottomLeft)
        if (axisOrdered.toSet().size == DOCUMENT_CORNER_COUNT &&
            isConvexQuadrilateral(axisOrdered)
        ) {
            return axisOrdered
        }
        val centerX = points.sumOf { point -> point.x } / points.size
        val centerY = points.sumOf { point -> point.y } / points.size
        val clockwise = points.sortedBy { point ->
            atan2(point.y - centerY, point.x - centerX)
        }
        val topLeftIndex = clockwise.indices.minBy { index ->
            clockwise[index].x + clockwise[index].y
        }
        return List(points.size) { offset ->
            clockwise[(topLeftIndex + offset) % clockwise.size]
        }
    }

    private fun hasUsableGeometry(corners: List<Point>, imageSize: Size): Boolean {
        val minimumSide = min(imageSize.width, imageSize.height) * MINIMUM_SIDE_RATIO
        return corners.indices.all { index ->
            distance(corners[index], corners[(index + 1) % corners.size]) >= minimumSide
        }
    }

    private fun contourProposal(
        contour: MatOfPoint,
        imageSize: Size,
        imageArea: Double,
    ): ContourProposal? {
        val area = abs(Imgproc.contourArea(contour))
        val areaRatio = area / imageArea
        if (areaRatio < MINIMUM_DOCUMENT_AREA) return null
        val bounds = Imgproc.boundingRect(contour)
        val minimumSide = min(imageSize.width, imageSize.height) * MINIMUM_SIDE_RATIO
        if (bounds.width < minimumSide || bounds.height < minimumSide) return null
        val boundsArea = bounds.width.toDouble() * bounds.height
        if (boundsArea <= 0.0) return null
        val fill = (area / boundsArea).coerceIn(0.0, 1.0)
        if (fill < MINIMUM_PROPOSAL_FILL) return null
        val centerX = bounds.x + (bounds.width / 2.0)
        val centerY = bounds.y + (bounds.height / 2.0)
        val normalizedDistance = hypot(
            (centerX - (imageSize.width / 2.0)) / max(1.0, imageSize.width / 2.0),
            (centerY - (imageSize.height / 2.0)) / max(1.0, imageSize.height / 2.0),
        ) / kotlin.math.sqrt(2.0)
        val centerScore = (1.0 - normalizedDistance).coerceIn(0.0, 1.0)
        val frameMargin = PROPOSAL_FRAME_MARGIN
        val frameTouches = listOf(
            bounds.x <= frameMargin,
            bounds.y <= frameMargin,
            bounds.x + bounds.width >= imageSize.width - frameMargin,
            bounds.y + bounds.height >= imageSize.height - frameMargin,
        ).count { touchesFrame -> touchesFrame }
        val boundaryScore = (1.0 - (frameTouches * 0.22)).coerceIn(0.0, 1.0)
        val priority = (fill * 0.38) +
            (areaPlausibility(areaRatio) * 0.08) +
            (centerScore * 0.18) +
            (boundaryScore * 0.36)
        return ContourProposal(contour, priority, bounds)
    }

    private fun deduplicateProposals(
        proposals: List<ContourProposal>,
    ): List<ContourProposal> {
        val accepted = mutableListOf<ContourProposal>()
        proposals.sortedByDescending(ContourProposal::priority).forEach { proposal ->
            val duplicate = accepted.any { existing ->
                rectangleIntersectionOverUnion(proposal.bounds, existing.bounds) >=
                    PROPOSAL_DUPLICATE_IOU
            }
            if (!duplicate) accepted.add(proposal)
        }
        return accepted
    }

    private fun rectangleIntersectionOverUnion(first: Rect, second: Rect): Double {
        val left = max(first.x, second.x)
        val top = max(first.y, second.y)
        val right = min(first.x + first.width, second.x + second.width)
        val bottom = min(first.y + first.height, second.y + second.height)
        if (right <= left || bottom <= top) return 0.0
        val intersection = (right - left).toDouble() * (bottom - top)
        val union = (first.width.toDouble() * first.height) +
            (second.width.toDouble() * second.height) - intersection
        return if (union <= 0.0) 0.0 else intersection / union
    }

    private fun refineCorners(corners: List<Point>, luminance: Mat): List<Point> {
        if (corners.any { point ->
                point.x < CORNER_REFINEMENT_MARGIN ||
                    point.y < CORNER_REFINEMENT_MARGIN ||
                    point.x >= luminance.cols() - CORNER_REFINEMENT_MARGIN ||
                    point.y >= luminance.rows() - CORNER_REFINEMENT_MARGIN
            }
        ) {
            return corners
        }
        val points = MatOfPoint2f(*corners.toTypedArray())
        return try {
            Imgproc.cornerSubPix(
                luminance,
                points,
                Size(CORNER_REFINEMENT_WINDOW, CORNER_REFINEMENT_WINDOW),
                Size(-1.0, -1.0),
                TermCriteria(
                    TermCriteria.EPS + TermCriteria.COUNT,
                    CORNER_REFINEMENT_ITERATIONS,
                    CORNER_REFINEMENT_EPSILON,
                ),
            )
            points.toArray().toList()
        } finally {
            points.release()
        }
    }

    private fun assessCandidate(
        proposedCorners: List<Point>,
        imageSize: Size,
        imageArea: Double,
        luminance: Mat,
        smoothedLuminance: Mat,
        textMask: Mat,
        colorMask: Mat,
        paperSurfaceMask: Mat,
        paperPixelMask: Mat,
        supportedEdges: Mat,
        tuning: DocumentDetectionTuning,
        fallback: Boolean,
    ): CandidateAssessment? {
        if (proposedCorners.size != DOCUMENT_CORNER_COUNT) return null
        val ordered = orderedCorners(proposedCorners.toTypedArray())
        if (!hasUsableGeometry(ordered, imageSize)) return null
        val refined = refineCorners(ordered, luminance)
        if (!isValidPerspectiveGeometry(refined, imageSize)) return null
        val polygon = MatOfPoint(*refined.toTypedArray())
        return try {
            val areaRatio = abs(Imgproc.contourArea(polygon)) / imageArea
            val normalizedCorners = refined.map { point ->
                Point(
                    point.x / max(1.0, imageSize.width - 1.0),
                    point.y / max(1.0, imageSize.height - 1.0),
                )
            }
            val evidence = candidateEvidence(
                corners = refined,
                luminance = luminance,
                smoothedLuminance = smoothedLuminance,
                textMask = textMask,
                colorMask = colorMask,
                paperSurfaceMask = paperSurfaceMask,
                paperPixelMask = paperPixelMask,
                supportedEdges = supportedEdges,
            )
            val evaluation = evaluateCandidate(
                normalizedCorners,
                areaRatio,
                evidence,
                tuning,
            )
            val acceptedFallback = fallback &&
                evaluation.score >= MINIMUM_FALLBACK_CONFIDENCE &&
                evaluation.rectangularity >= MINIMUM_FALLBACK_RECTANGULARITY &&
                evaluation.aspectRatioScore > 0.0 &&
                areaRatio in MINIMUM_FALLBACK_AREA_RATIO..MAXIMUM_FALLBACK_AREA_RATIO &&
                evidence.borderAverage >= MINIMUM_FALLBACK_BORDER_SUPPORT &&
                (
                    evidence.paperProbability >= MINIMUM_FALLBACK_PAPER_PROBABILITY ||
                        evidence.boundaryPolarity >= MINIMUM_FALLBACK_BOUNDARY_POLARITY
                    ) &&
                evaluation.rejectionReason != "heavy_image_border_contact"
            val accepted = evaluation.rejectionReason == null || acceptedFallback
            CandidateAssessment(
                candidate = if (accepted) {
                    DetectionCandidate(
                        corners = normalizedCorners,
                        confidence = evaluation.score,
                        score = evaluation.score,
                        textDensity = evidence.textDensity,
                        paperProbability = evidence.paperProbability,
                        marginQuietness = evidence.marginQuietness,
                        fallback = fallback,
                    )
                } else {
                    null
                },
                diagnostic = CandidateDiagnostic(
                    score = evaluation.score,
                    textDensity = evidence.textDensity,
                    paperProbability = evidence.paperProbability,
                    marginQuietness = evidence.marginQuietness,
                    temporalStability = 0.0,
                    borderConfidence = evidence.borderAverage,
                    edgeDensity = evidence.edgeDensity,
                    rectangularity = evaluation.rectangularity,
                    aspectRatioScore = evaluation.aspectRatioScore,
                    areaRatio = areaRatio,
                    fallback = fallback,
                    rejectionReason = evaluation.rejectionReason
                        ?.takeUnless { acceptedFallback },
                ),
            )
        } finally {
            polygon.release()
        }
    }

    private fun candidateEvidence(
        corners: List<Point>,
        luminance: Mat,
        smoothedLuminance: Mat,
        textMask: Mat,
        colorMask: Mat,
        paperSurfaceMask: Mat,
        paperPixelMask: Mat,
        supportedEdges: Mat,
    ): CandidateEvidence {
        val center = Point(
            corners.sumOf { point -> point.x } / corners.size,
            corners.sumOf { point -> point.y } / corners.size,
        )
        val documentMask = polygonMask(corners, luminance.size())
        val interiorCorners = scaleCorners(
            corners,
            center,
            INTERIOR_POLYGON_SCALE,
            luminance.size(),
        )
        val interiorMask = polygonMask(interiorCorners, luminance.size())
        val coreCorners = scaleCorners(
            corners,
            center,
            CORE_CONTENT_POLYGON_SCALE,
            luminance.size(),
        )
        val coreMask = polygonMask(coreCorners, luminance.size())
        val outerCorners = scaleCorners(
            corners,
            center,
            OUTER_POLYGON_SCALE,
            luminance.size(),
        )
        val outerMask = polygonMask(outerCorners, luminance.size())
        val surroundingRing = Mat()
        val marginRing = Mat()
        val contentMask = Mat()
        val interiorEdgePixels = Mat()
        val coreContentPixels = Mat()
        val marginContentPixels = Mat()
        val textPixels = Mat()
        val colorPixels = Mat()
        val paperSurfacePixels = Mat()
        val cleanPaperPixels = Mat()
        val surroundingPaperPixels = Mat()
        val mean = MatOfDouble()
        val deviation = MatOfDouble()
        return try {
            Core.subtract(outerMask, documentMask, surroundingRing)
            Core.subtract(interiorMask, coreMask, marginRing)
            Core.bitwise_or(textMask, colorMask, contentMask)
            val interiorPixels = Core.countNonZero(interiorMask).coerceAtLeast(1)
            Core.bitwise_and(supportedEdges, interiorMask, interiorEdgePixels)
            val edgeDensity = Core.countNonZero(interiorEdgePixels).toDouble() /
                interiorPixels
            val interiorMean = Core.mean(luminance, interiorMask).`val`[0]
            val surroundingPixels = Core.countNonZero(surroundingRing)
            val surroundingMean = if (surroundingPixels == 0) {
                Core.mean(luminance).`val`[0]
            } else {
                Core.mean(luminance, surroundingRing).`val`[0]
            }
            Core.meanStdDev(smoothedLuminance, mean, deviation, interiorMask)
            val illuminationDeviation = deviation.toArray().firstOrNull() ?: 48.0
            Core.bitwise_and(textMask, interiorMask, textPixels)
            val textDensity = Core.countNonZero(textPixels).toDouble() / interiorPixels
            Core.bitwise_and(colorMask, interiorMask, colorPixels)
            val colorDensity = Core.countNonZero(colorPixels).toDouble() / interiorPixels
            val corePixels = Core.countNonZero(coreMask).coerceAtLeast(1)
            val marginPixels = Core.countNonZero(marginRing).coerceAtLeast(1)
            Core.bitwise_and(contentMask, coreMask, coreContentPixels)
            Core.bitwise_and(contentMask, marginRing, marginContentPixels)
            val coreContentDensity = Core.countNonZero(coreContentPixels).toDouble() /
                corePixels
            val marginContentDensity = Core.countNonZero(marginContentPixels).toDouble() /
                marginPixels
            val marginQuietness = if (
                coreContentDensity < MINIMUM_MEANINGFUL_CONTENT_DENSITY &&
                marginContentDensity < MINIMUM_MEANINGFUL_CONTENT_DENSITY
            ) {
                NEUTRAL_BLANK_MARGIN_SCORE
            } else {
                (1.0 - (
                    marginContentDensity /
                        max(coreContentDensity, MINIMUM_MEANINGFUL_CONTENT_DENSITY)
                    )).coerceIn(0.0, 1.0)
            }
            Core.bitwise_and(paperSurfaceMask, interiorMask, paperSurfacePixels)
            val paperCoverage = Core.countNonZero(paperSurfacePixels).toDouble() /
                interiorPixels
            Core.bitwise_and(paperPixelMask, interiorMask, cleanPaperPixels)
            val cleanPaperCoverage = Core.countNonZero(cleanPaperPixels).toDouble() /
                interiorPixels
            Core.bitwise_and(paperSurfaceMask, surroundingRing, surroundingPaperPixels)
            val surroundingPaperCoverage = if (surroundingPixels == 0) {
                0.0
            } else {
                Core.countNonZero(surroundingPaperPixels).toDouble() / surroundingPixels
            }
            val interiorPolygon = MatOfPoint(*interiorCorners.toTypedArray())
            val textRegion = textPixels.submat(Imgproc.boundingRect(interiorPolygon))
            val textStructure = try {
                textStructureScore(textRegion)
            } finally {
                textRegion.release()
                interiorPolygon.release()
            }
            val border = borderEvidence(corners, supportedEdges)
            val boundaryPolarity = boundaryPaperEvidence(
                corners,
                luminance,
                supportedEdges,
            )
            val brightnessScore = ((interiorMean - 52.0) / 170.0).coerceIn(0.0, 1.0)
            val meanDifference = interiorMean - surroundingMean
            val positiveSeparation = (meanDifference / 42.0).coerceIn(0.0, 1.0)
            val absoluteSeparation = ((abs(meanDifference) - 4.0) / 48.0)
                .coerceIn(0.0, 1.0)
            val illuminationUniformity = (
                1.0 - (illuminationDeviation / MAXIMUM_PAPER_ILLUMINATION_DEVIATION)
                ).coerceIn(0.0, 1.0)
            val adaptivePaperCoverage = (cleanPaperCoverage /
                TARGET_CLEAN_PAPER_COVERAGE).coerceIn(0.0, 1.0)
            val paperSeparation = (
                (paperCoverage - surroundingPaperCoverage) /
                    TARGET_PAPER_COVERAGE_SEPARATION
                ).coerceIn(0.0, 1.0)
            val contentDensity = (textDensity + colorDensity).coerceIn(0.0, 1.0)
            val blankProbability = (
                paperCoverage *
                    (1.0 - (contentDensity / TARGET_DOCUMENT_CONTENT_DENSITY)
                        .coerceIn(0.0, 1.0)) *
                    (1.0 - textStructure)
                ).coerceIn(0.0, 1.0)
            CandidateEvidence(
                paperProbability = (
                    (adaptivePaperCoverage * 0.25) +
                        (paperSeparation * 0.20) +
                        (brightnessScore * 0.08) +
                        (positiveSeparation * 0.06) +
                        (absoluteSeparation * 0.04) +
                        (illuminationUniformity * 0.12) +
                        (boundaryPolarity * 0.25)
                    ).coerceIn(0.0, 1.0),
                textProbability = textDensityScore(textDensity),
                textStructure = textStructure,
                textDensity = textDensity,
                colorDensity = colorDensity,
                paperCoverage = paperCoverage,
                surroundingPaperCoverage = surroundingPaperCoverage,
                blankProbability = blankProbability,
                marginQuietness = marginQuietness,
                edgeDensity = edgeDensity,
                borderAverage = border.average,
                borderMinimum = border.minimum,
                cornerConfidence = border.cornerConfidence,
                boundaryPolarity = boundaryPolarity,
            )
        } finally {
            deviation.release()
            mean.release()
            marginContentPixels.release()
            coreContentPixels.release()
            contentMask.release()
            interiorEdgePixels.release()
            marginRing.release()
            surroundingPaperPixels.release()
            cleanPaperPixels.release()
            paperSurfacePixels.release()
            colorPixels.release()
            textPixels.release()
            surroundingRing.release()
            outerMask.release()
            coreMask.release()
            interiorMask.release()
            documentMask.release()
        }
    }

    private fun boundaryPaperEvidence(
        corners: List<Point>,
        luminance: Mat,
        supportedEdges: Mat,
    ): Double {
        val center = Point(
            corners.sumOf { point -> point.x } / corners.size,
            corners.sumOf { point -> point.y } / corners.size,
        )
        return corners.indices.map { index ->
            val start = corners[index]
            val end = corners[(index + 1) % corners.size]
            val dx = end.x - start.x
            val dy = end.y - start.y
            val length = hypot(dx, dy).coerceAtLeast(1.0)
            val midpoint = Point((start.x + end.x) / 2.0, (start.y + end.y) / 2.0)
            var normalX = -dy / length
            var normalY = dx / length
            if (
                (normalX * (midpoint.x - center.x)) +
                (normalY * (midpoint.y - center.y)) < 0.0
            ) {
                normalX = -normalX
                normalY = -normalY
            }
            edgeEvidence(
                start = start,
                end = end,
                normalX = normalX,
                normalY = normalY,
                offset = 0.0,
                gray = luminance,
                response = supportedEdges,
            ).paperPolarity
        }.average()
    }

    private fun textStructureScore(textPixels: Mat): Double {
        val connected = Mat()
        val hierarchy = Mat()
        val contours = mutableListOf<MatOfPoint>()
        val kernelWidth = (textPixels.cols() / TEXT_LINE_KERNEL_DIVISOR)
            .coerceIn(MINIMUM_TEXT_LINE_KERNEL, MAXIMUM_TEXT_LINE_KERNEL)
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_RECT,
            Size(kernelWidth.toDouble(), 1.0),
        )
        return try {
            Imgproc.morphologyEx(
                textPixels,
                connected,
                Imgproc.MORPH_CLOSE,
                kernel,
            )
            Imgproc.findContours(
                connected,
                contours,
                hierarchy,
                Imgproc.RETR_EXTERNAL,
                Imgproc.CHAIN_APPROX_SIMPLE,
            )
            val lineWidths = contours.mapNotNull { contour ->
                val bounds = Imgproc.boundingRect(contour)
                val widthRatio = bounds.width.toDouble() / textPixels.cols()
                val heightRatio = bounds.height.toDouble() / textPixels.rows()
                widthRatio.takeIf {
                    widthRatio >= MINIMUM_TEXT_LINE_WIDTH_RATIO &&
                        heightRatio <= MAXIMUM_TEXT_LINE_HEIGHT_RATIO
                }
            }
            if (lineWidths.isEmpty()) {
                0.0
            } else {
                val countScore = (lineWidths.size / IDEAL_TEXT_LINE_COUNT)
                    .coerceIn(0.0, 1.0)
                val coverageScore = (lineWidths.sum() / IDEAL_TEXT_LINE_COVERAGE)
                    .coerceIn(0.0, 1.0)
                (countScore * 0.62) + (coverageScore * 0.38)
            }
        } finally {
            contours.forEach(Mat::release)
            kernel.release()
            hierarchy.release()
            connected.release()
        }
    }

    private fun borderEvidence(
        corners: List<Point>,
        supportedEdges: Mat,
    ): BorderEvidence {
        val lineMask = Mat.zeros(supportedEdges.size(), CvType.CV_8UC1)
        val scores = mutableListOf<Double>()
        return try {
            for (index in corners.indices) {
                lineMask.setTo(Scalar.all(0.0))
                Imgproc.line(
                    lineMask,
                    corners[index],
                    corners[(index + 1) % corners.size],
                    Scalar.all(255.0),
                    EDGE_SUPPORT_THICKNESS,
                    Imgproc.LINE_AA,
                )
                scores.add(
                    (Core.mean(supportedEdges, lineMask).`val`[0] / 255.0)
                        .coerceIn(0.0, 1.0),
                )
            }
            val radius = max(
                MINIMUM_CORNER_SAMPLE_RADIUS,
                min(supportedEdges.cols(), supportedEdges.rows()) /
                    CORNER_SAMPLE_DIVISOR,
            )
            val cornerScores = corners.map { point ->
                val left = (point.x.roundToInt() - radius).coerceAtLeast(0)
                val top = (point.y.roundToInt() - radius).coerceAtLeast(0)
                val right = (point.x.roundToInt() + radius + 1)
                    .coerceAtMost(supportedEdges.cols())
                val bottom = (point.y.roundToInt() + radius + 1)
                    .coerceAtMost(supportedEdges.rows())
                if (right <= left || bottom <= top) {
                    0.0
                } else {
                    val region = supportedEdges.submat(
                        Rect(left, top, right - left, bottom - top),
                    )
                    try {
                        (Core.mean(region).`val`[0] / 255.0).coerceIn(0.0, 1.0)
                    } finally {
                        region.release()
                    }
                }
            }
            BorderEvidence(
                average = scores.average(),
                minimum = scores.min(),
                cornerConfidence = cornerScores.average(),
            )
        } finally {
            lineMask.release()
        }
    }

    private fun polygonMask(corners: List<Point>, size: Size): Mat {
        val mask = Mat.zeros(size, CvType.CV_8UC1)
        val polygon = MatOfPoint(*corners.toTypedArray())
        try {
            Imgproc.fillConvexPoly(mask, polygon, Scalar.all(255.0), Imgproc.LINE_AA)
        } finally {
            polygon.release()
        }
        return mask
    }

    private fun scaleCorners(
        corners: List<Point>,
        center: Point,
        scale: Double,
        size: Size,
    ): List<Point> {
        return corners.map { point ->
            Point(
                (center.x + ((point.x - center.x) * scale))
                    .coerceIn(0.0, max(0.0, size.width - 1.0)),
                (center.y + ((point.y - center.y) * scale))
                    .coerceIn(0.0, max(0.0, size.height - 1.0)),
            )
        }
    }

    private fun textDensityScore(density: Double): Double {
        return when {
            density <= MINIMUM_TEXT_DENSITY ->
                (density / MINIMUM_TEXT_DENSITY) * 0.28
            density <= IDEAL_TEXT_DENSITY ->
                0.28 + (
                    ((density - MINIMUM_TEXT_DENSITY) /
                        (IDEAL_TEXT_DENSITY - MINIMUM_TEXT_DENSITY)) * 0.72
                    )
            density <= MAXIMUM_DOCUMENT_TEXT_DENSITY ->
                1.0 - (
                    ((density - IDEAL_TEXT_DENSITY) /
                        (MAXIMUM_DOCUMENT_TEXT_DENSITY - IDEAL_TEXT_DENSITY)) * 0.42
                    )
            density >= MAXIMUM_TEXTURE_DENSITY -> 0.0
            else -> 0.58 * (
                1.0 -
                    ((density - MAXIMUM_DOCUMENT_TEXT_DENSITY) /
                        (MAXIMUM_TEXTURE_DENSITY - MAXIMUM_DOCUMENT_TEXT_DENSITY))
                )
        }.coerceIn(0.0, 1.0)
    }

    private fun edgeDensityScore(density: Double): Double {
        return when {
            density <= MINIMUM_DOCUMENT_EDGE_DENSITY ->
                density / MINIMUM_DOCUMENT_EDGE_DENSITY
            density <= IDEAL_DOCUMENT_EDGE_DENSITY -> 1.0
            density >= MAXIMUM_DOCUMENT_EDGE_DENSITY -> 0.0
            else -> 1.0 - (
                (density - IDEAL_DOCUMENT_EDGE_DENSITY) /
                    (MAXIMUM_DOCUMENT_EDGE_DENSITY - IDEAL_DOCUMENT_EDGE_DENSITY)
                )
        }.coerceIn(0.0, 1.0)
    }

    private fun evaluateCandidate(
        corners: List<Point>,
        areaRatio: Double,
        evidence: CandidateEvidence,
        tuning: DocumentDetectionTuning,
    ): CandidateEvaluation {
        var cosineTotal = 0.0
        for (index in corners.indices) {
            val previous = corners[Math.floorMod(index - 1, corners.size)]
            val current = corners[index]
            val next = corners[(index + 1) % corners.size]
            val ax = previous.x - current.x
            val ay = previous.y - current.y
            val bx = next.x - current.x
            val by = next.y - current.y
            val denominator = hypot(ax, ay) * hypot(bx, by)
            if (denominator > 0.0) {
                cosineTotal += abs((ax * bx) + (ay * by)) / denominator
            }
        }
        val rectangularity = (1.0 - ((cosineTotal / corners.size) / 0.35))
            .coerceIn(0.0, 1.0)
        val topWidth = distance(corners[0], corners[1])
        val bottomWidth = distance(corners[3], corners[2])
        val leftHeight = distance(corners[0], corners[3])
        val rightHeight = distance(corners[1], corners[2])
        val width = max(topWidth, bottomWidth)
        val height = max(leftHeight, rightHeight)
        val aspectRatio = max(width, height) / max(0.0001, min(width, height))
        val aspectScore = when {
            aspectRatio <= 1.1 -> 0.72
            aspectRatio <= 1.9 -> 1.0
            aspectRatio <= 3.5 -> 0.90
            aspectRatio <= 6.0 -> 0.76
            aspectRatio <= MAXIMUM_DOCUMENT_ASPECT_RATIO -> 0.58
            else -> 0.0
        }
        val areaScore = areaPlausibility(areaRatio)
        val interiorEdgeScore = edgeDensityScore(evidence.edgeDensity)
        val borderTouches = corners.count { point ->
            min(min(point.x, 1.0 - point.x), min(point.y, 1.0 - point.y)) <
                BORDER_TOUCH_THRESHOLD
        }
        val fullFrameLike = borderTouches >= 3 && areaRatio >= LARGE_FRAME_AREA
        val hasBoundaryEvidence =
            evidence.borderAverage >= MINIMUM_FULL_FRAME_BORDER_SUPPORT ||
                evidence.boundaryPolarity >= MINIMUM_FULL_FRAME_BOUNDARY_POLARITY
        val hasContentEvidence =
            evidence.textProbability >= MINIMUM_FULL_FRAME_TEXT_PROBABILITY ||
                evidence.textStructure >= MINIMUM_FULL_FRAME_TEXT_STRUCTURE ||
                evidence.colorDensity >= MINIMUM_FULL_FRAME_COLOR_DENSITY
        val hasBlankPageEvidence =
            evidence.paperProbability >= MINIMUM_BLANK_FULL_FRAME_PAPER_PROBABILITY &&
                evidence.borderAverage >= MINIMUM_BLANK_FULL_FRAME_BORDER_SUPPORT
        val supportedFullFramePage = fullFrameLike &&
            evidence.paperProbability >= MINIMUM_FULL_FRAME_PAPER_PROBABILITY &&
            hasBoundaryEvidence &&
            (hasContentEvidence || hasBlankPageEvidence)
        val borderPenalty = when {
            supportedFullFramePage -> borderTouches * SUPPORTED_FRAME_BORDER_PENALTY
            borderTouches == corners.size && areaRatio >= FULL_FRAME_AREA ->
                FULL_FRAME_BORDER_PENALTY
            fullFrameLike -> LARGE_FRAME_BORDER_PENALTY
            else -> borderTouches * PARTIAL_BORDER_PENALTY
        }
        val paperSimilarity = (
            1.0 - abs(
                evidence.paperCoverage - evidence.surroundingPaperCoverage,
            )
            ).coerceIn(0.0, 1.0)
        val lowInformation = (
            1.0 - (
                (evidence.textDensity + evidence.colorDensity) /
                    TARGET_DOCUMENT_CONTENT_DENSITY
                ).coerceIn(0.0, 1.0)
            ).coerceIn(0.0, 1.0)
        val backgroundPenalty = (
            (evidence.blankProbability * BLANK_REGION_PENALTY) +
                (paperSimilarity * lowInformation * BACKGROUND_SIMILARITY_PENALTY) +
                if (fullFrameLike && !supportedFullFramePage) {
                    BACKGROUND_RECTANGLE_PENALTY
                } else {
                    0.0
                }
            ).coerceIn(0.0, MAXIMUM_BACKGROUND_PENALTY)
        val rejectionReason = when {
            aspectScore <= 0.0 -> "impossible_aspect_ratio"
            rectangularity < MINIMUM_RECTANGLE_CONFIDENCE ->
                "poor_rectangle_confidence"
            fullFrameLike && !supportedFullFramePage ->
                "heavy_image_border_contact"
            evidence.textDensity < REJECTION_TEXT_DENSITY &&
                evidence.colorDensity < REJECTION_COLOR_DENSITY &&
                evidence.textStructure < REJECTION_TEXT_STRUCTURE &&
                evidence.borderMinimum < REJECTION_BORDER_SUPPORT &&
                evidence.paperProbability < MAXIMUM_LOW_CONTENT_PAPER_PROBABILITY &&
                evidence.boundaryPolarity < MINIMUM_LOW_CONTENT_BOUNDARY_POLARITY ->
                "very_low_text_density"
            evidence.blankProbability >= MAXIMUM_BLANK_PROBABILITY &&
                evidence.borderAverage < MINIMUM_BLANK_PAGE_BORDER_SUPPORT ->
                "mostly_blank_region"
            evidence.paperProbability < MINIMUM_PAPER_PROBABILITY &&
                evidence.boundaryPolarity < MINIMUM_PAPER_BOUNDARY_POLARITY ->
                "low_paper_probability"
            else -> null
        }
        val textEvidenceScale = tuning.textEvidenceWeight / 0.22
        val score = (
            (evidence.paperProbability * 0.18 *
                (tuning.paperProbabilityWeight / 0.21)) +
                (evidence.textProbability * 0.11 * textEvidenceScale) +
                (evidence.textStructure * 0.05 * textEvidenceScale) +
                (rectangularity * 0.14) +
                (evidence.cornerConfidence * 0.08 *
                    (tuning.cornerConfidenceWeight / 0.08)) +
                (aspectScore * 0.07 * (tuning.aspectRatioWeight / 0.05)) +
                (evidence.borderAverage * 0.07) +
                (evidence.borderMinimum * 0.06) +
                (evidence.marginQuietness * 0.08) +
                (areaScore * 0.08) +
                (interiorEdgeScore * 0.08) -
                borderPenalty -
                (backgroundPenalty * tuning.backgroundPenaltyScale)
            ).coerceIn(0.0, 1.0)
        return CandidateEvaluation(
            score = score,
            rejectionReason = rejectionReason,
            rectangularity = rectangularity,
            aspectRatioScore = aspectScore,
            areaScore = areaScore,
            edgeDensityScore = interiorEdgeScore,
        )
    }

    private fun areaPlausibility(areaRatio: Double): Double {
        return when {
            areaRatio < COMFORTABLE_SMALL_DOCUMENT_AREA ->
                (areaRatio / COMFORTABLE_SMALL_DOCUMENT_AREA) * 0.78
            areaRatio <= LARGE_FRAME_AREA -> 1.0
            areaRatio <= FULL_FRAME_AREA ->
                1.0 - (
                    ((areaRatio - LARGE_FRAME_AREA) /
                        (FULL_FRAME_AREA - LARGE_FRAME_AREA)) * 0.28
                    )
            else -> 0.60
        }.coerceIn(0.0, 1.0)
    }

    private fun detectionMap(candidate: DetectionCandidate?): Map<String, Any> {
        if (candidate == null) {
            return mapOf("detected" to false, "confidence" to 0.0)
        }
        return mapOf(
            "detected" to true,
            "confidence" to candidate.confidence,
            "candidateScore" to candidate.score,
            "chosenCandidateScore" to candidate.score,
            "textDensity" to candidate.textDensity,
            "paperProbability" to candidate.paperProbability,
            "marginQuietness" to candidate.marginQuietness,
            "fallback" to candidate.fallback,
            "rejectionReason" to "none",
            "corners" to candidate.corners.flatMap { point -> listOf(point.x, point.y) },
        )
    }

    private fun boundedResize(source: Mat, maximumDimension: Int): Mat {
        val largest = max(source.cols(), source.rows())
        if (largest <= maximumDimension) return source
        val scale = maximumDimension.toDouble() / largest
        return Mat().also { output ->
            Imgproc.resize(
                source,
                output,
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

    private fun rotate(source: Mat, degrees: Int): Mat {
        val normalized = Math.floorMod(degrees, 360)
        if (normalized == 0) return source
        val rotationCode = when (normalized) {
            90 -> Core.ROTATE_90_CLOCKWISE
            180 -> Core.ROTATE_180
            270 -> Core.ROTATE_90_COUNTERCLOCKWISE
            else -> return source
        }
        return Mat().also { output -> Core.rotate(source, output, rotationCode) }
    }

    private fun distance(a: Point, b: Point): Double = hypot(a.x - b.x, a.y - b.y)

    private data class DetectionCandidate(
        val corners: List<Point>,
        val confidence: Double,
        val score: Double = confidence,
        val textDensity: Double = 0.0,
        val paperProbability: Double = 0.0,
        val marginQuietness: Double = 0.0,
        val fallback: Boolean = false,
    ) {
        val center: Point
            get() = Point(
                corners.sumOf { point -> point.x } / corners.size,
                corners.sumOf { point -> point.y } / corners.size,
            )
    }

    private data class ContourProposal(
        val contour: MatOfPoint,
        val priority: Double,
        val bounds: Rect,
    )

    private data class SnappedEdge(
        val start: Point,
        val end: Point,
    )

    private data class DetectedLine(
        val start: Point,
        val end: Point,
        val angle: Double,
        val length: Double,
    ) {
        fun asEdge(): SnappedEdge = SnappedEdge(start, end)
    }

    private data class PositionedLine(
        val line: DetectedLine,
        val position: Double,
    )

    private data class EdgeEvidence(
        val score: Double,
        val coverage: Double,
        val paperPolarity: Double,
    ) {
        companion object {
            val empty = EdgeEvidence(score = 0.0, coverage = 0.0, paperPolarity = 0.0)
        }
    }

    private data class EdgeSample(
        val point: Point,
        val offset: Double,
    )

    private data class DetectionAnalysis(
        val selected: DetectionCandidate?,
        val diagnostics: List<CandidateDiagnostic>,
        val debugArtifacts: GeometryDebugArtifacts? = null,
        val confidences: GeometryConfidences = GeometryConfidences(),
    )

    private data class CandidateDiagnostic(
        val score: Double,
        val textDensity: Double,
        val paperProbability: Double,
        val marginQuietness: Double,
        val temporalStability: Double,
        val borderConfidence: Double,
        val edgeDensity: Double,
        val rectangularity: Double,
        val aspectRatioScore: Double,
        val areaRatio: Double,
        val fallback: Boolean,
        val rejectionReason: String?,
        val confidences: GeometryConfidences = GeometryConfidences(),
    ) {
        fun toMap(): Map<String, Any> = mapOf(
            "score" to score,
            "textDensity" to textDensity,
            "paperProbability" to paperProbability,
            "marginQuietness" to marginQuietness,
            "temporalStability" to temporalStability,
            "borderConfidence" to borderConfidence,
            "edgeDensity" to edgeDensity,
            "rectangularity" to rectangularity,
            "aspectRatioScore" to aspectRatioScore,
            "areaRatio" to areaRatio,
            "fallback" to fallback,
            "rejectionReason" to (rejectionReason ?: "none"),
        ) + confidences.toMap()
    }

    private data class CandidateEvaluation(
        val score: Double,
        val rejectionReason: String?,
        val rectangularity: Double,
        val aspectRatioScore: Double,
        val areaScore: Double,
        val edgeDensityScore: Double,
    )

    private data class CandidateAssessment(
        val candidate: DetectionCandidate?,
        val diagnostic: CandidateDiagnostic,
    )

    private data class CandidateEvidence(
        val paperProbability: Double,
        val textProbability: Double,
        val textStructure: Double,
        val textDensity: Double,
        val colorDensity: Double,
        val paperCoverage: Double,
        val surroundingPaperCoverage: Double,
        val blankProbability: Double,
        val marginQuietness: Double,
        val edgeDensity: Double,
        val borderAverage: Double,
        val borderMinimum: Double,
        val cornerConfidence: Double,
        val boundaryPolarity: Double,
    )

    private data class BorderEvidence(
        val average: Double,
        val minimum: Double,
        val cornerConfidence: Double,
    )

    private enum class RectifiedSide {
        TOP,
        RIGHT,
        BOTTOM,
        LEFT,
    }

    private data class RectifiedLineEvidence(
        val score: Double,
        val coverage: Double,
        val continuity: Double,
    )

    internal companion object {
        const val ANALYSIS_MAXIMUM_DIMENSION = 720
        const val PREVIEW_MAXIMUM_DIMENSION = 1600
        const val THUMBNAIL_MAXIMUM_DIMENSION = 320
        const val MINIMUM_PREVIEW_DIMENSION = 64
        const val MINIMUM_DOCUMENT_AREA = 0.025
        const val COMFORTABLE_SMALL_DOCUMENT_AREA = 0.075
        const val MAXIMUM_PROPOSALS_PER_SOURCE = 14
        const val MAXIMUM_TOTAL_PROPOSALS = 34
        const val PROPOSAL_DUPLICATE_IOU = 0.84
        const val MINIMUM_CONFIDENCE = 0.35
        const val STRONG_DETECTION_CONFIDENCE = 0.58
        const val MINIMUM_FALLBACK_CONFIDENCE = 0.24
        const val MINIMUM_FALLBACK_RECTANGULARITY = 0.48
        const val MINIMUM_FALLBACK_AREA_RATIO = 0.035
        const val MAXIMUM_FALLBACK_AREA_RATIO = 0.985
        const val MAXIMUM_FALLBACK_QUADRILATERALS = 12
        const val MINIMUM_FALLBACK_BORDER_SUPPORT = 0.10
        const val MINIMUM_FALLBACK_PAPER_PROBABILITY = 0.14
        const val MINIMUM_FALLBACK_BOUNDARY_POLARITY = 0.055
        const val MINIMUM_PAPER_PROBABILITY = 0.16
        const val MINIMUM_LOW_PAPER_TEXT_STRUCTURE = 0.28
        const val MINIMUM_SIDE_RATIO = 0.045
        const val MINIMUM_PROPOSAL_FILL = 0.20
        const val PROPOSAL_FRAME_MARGIN = 3
        const val MINIMUM_RECTANGULAR_FILL = 0.58
        const val MAXIMUM_DOCUMENT_ASPECT_RATIO = 9.0
        const val ROI_PADDING_RATIO = 0.14
        const val MINIMUM_ROI_PADDING = 0.035
        const val MINIMUM_ROI_DIMENSION = 160
        const val MINIMUM_CANNY_LOW = 28.0
        const val MINIMUM_CANNY_HIGH = 72.0
        const val MAXIMUM_CANNY_HIGH = 210.0
        const val CANNY_LOW_RATIO = 0.42
        const val GRADIENT_THRESHOLD_RATIO = 0.55
        const val PAPER_REGION_KERNEL = 11.0
        const val PAPER_REGION_BLUR_SIGMA = 5.0
        const val ADAPTIVE_PAPER_BLOCK_SIZE = 51
        const val ADAPTIVE_PAPER_BIAS = -2.0
        const val COLOR_PAPER_SUPPORT_KERNEL = 11.0
        const val PAPER_NORMALIZATION_TARGET = 224.0
        const val DETECTION_COLOR_KERNEL = 3.0
        const val MINIMUM_DETECTION_COLOR_SATURATION = 24.0
        const val EDGE_SUPPORT_THICKNESS = 5
        const val TEXT_THRESHOLD_BLOCK_SIZE = 31
        const val TEXT_THRESHOLD_CONSTANT = 12.0
        const val INTERIOR_POLYGON_SCALE = 0.90
        const val CORE_CONTENT_POLYGON_SCALE = 0.72
        const val OUTER_POLYGON_SCALE = 1.055
        const val MINIMUM_MEANINGFUL_CONTENT_DENSITY = 0.004
        const val NEUTRAL_BLANK_MARGIN_SCORE = 0.50
        const val MAXIMUM_PAPER_ILLUMINATION_DEVIATION = 44.0
        const val TARGET_CLEAN_PAPER_COVERAGE = 0.68
        const val TARGET_PAPER_COVERAGE_SEPARATION = 0.34
        const val TARGET_DOCUMENT_CONTENT_DENSITY = 0.018
        const val MINIMUM_TEXT_DENSITY = 0.003
        const val IDEAL_TEXT_DENSITY = 0.055
        const val MAXIMUM_DOCUMENT_TEXT_DENSITY = 0.22
        const val MAXIMUM_TEXTURE_DENSITY = 0.42
        const val MINIMUM_DOCUMENT_EDGE_DENSITY = 0.006
        const val IDEAL_DOCUMENT_EDGE_DENSITY = 0.10
        const val MAXIMUM_DOCUMENT_EDGE_DENSITY = 0.48
        const val TEXT_LINE_KERNEL_DIVISOR = 52
        const val MINIMUM_TEXT_LINE_KERNEL = 7
        const val MAXIMUM_TEXT_LINE_KERNEL = 19
        const val MINIMUM_TEXT_LINE_WIDTH_RATIO = 0.025
        const val MAXIMUM_TEXT_LINE_HEIGHT_RATIO = 0.085
        const val IDEAL_TEXT_LINE_COUNT = 7.0
        const val IDEAL_TEXT_LINE_COVERAGE = 1.35
        const val MINIMUM_CORNER_SAMPLE_RADIUS = 5
        const val CORNER_SAMPLE_DIVISOR = 72
        const val BORDER_TOUCH_THRESHOLD = 0.012
        const val MINIMUM_RECTANGLE_CONFIDENCE = 0.42
        const val REJECTION_TEXT_DENSITY = 0.0008
        const val REJECTION_COLOR_DENSITY = 0.003
        const val REJECTION_TEXT_STRUCTURE = 0.08
        const val REJECTION_BORDER_SUPPORT = 0.18
        const val MAXIMUM_LOW_CONTENT_PAPER_PROBABILITY = 0.52
        const val MINIMUM_LOW_CONTENT_BOUNDARY_POLARITY = 0.14
        const val MAXIMUM_BLANK_PROBABILITY = 0.90
        const val MINIMUM_BLANK_PAGE_BORDER_SUPPORT = 0.30
        const val MINIMUM_PAPER_BOUNDARY_POLARITY = 0.08
        const val BLANK_REGION_PENALTY = 0.20
        const val BACKGROUND_SIMILARITY_PENALTY = 0.18
        const val MAXIMUM_BACKGROUND_PENALTY = 0.38
        const val LARGE_FRAME_AREA = 0.72
        const val FULL_FRAME_AREA = 0.84
        const val MINIMUM_FULL_FRAME_PAPER_PROBABILITY = 0.56
        const val MINIMUM_FULL_FRAME_BORDER_SUPPORT = 0.24
        const val MINIMUM_FULL_FRAME_BOUNDARY_POLARITY = 0.10
        const val MINIMUM_FULL_FRAME_TEXT_PROBABILITY = 0.18
        const val MINIMUM_FULL_FRAME_TEXT_STRUCTURE = 0.16
        const val MINIMUM_FULL_FRAME_COLOR_DENSITY = 0.004
        const val MINIMUM_BLANK_FULL_FRAME_PAPER_PROBABILITY = 0.72
        const val MINIMUM_BLANK_FULL_FRAME_BORDER_SUPPORT = 0.34
        const val FULL_FRAME_BORDER_PENALTY = 0.38
        const val LARGE_FRAME_BORDER_PENALTY = 0.22
        const val BACKGROUND_RECTANGLE_PENALTY = 0.16
        const val PARTIAL_BORDER_PENALTY = 0.018
        const val SUPPORTED_FRAME_BORDER_PENALTY = 0.006
        const val BACKGROUND_RECTANGLE_AREA = 0.52
        const val MINIMUM_BACKGROUND_TEXT_PROBABILITY = 0.34
        const val MINIMUM_BACKGROUND_TEXT_STRUCTURE = 0.24
        const val MINIMUM_BACKGROUND_PAPER_PROBABILITY = 0.58
        const val MAXIMUM_NESTED_AREA_RATIO = 0.84
        const val MINIMUM_NESTED_AREA_RATIO = 0.07
        const val MINIMUM_NESTED_FOREGROUND_ADVANTAGE = 0.075
        const val NESTED_CANDIDATE_BASE_PENALTY = 0.08
        const val NESTED_CANDIDATE_ADVANTAGE_WEIGHT = 0.42
        const val NESTED_CANDIDATE_AREA_WEIGHT = 0.05
        const val MAXIMUM_NESTED_CANDIDATE_PENALTY = 0.24
        const val MINIMUM_CONTAINMENT_CROSS_PRODUCT = 0.0000001
        const val CORNER_REFINEMENT_MARGIN = 7.0
        const val CORNER_REFINEMENT_WINDOW = 5.0
        const val CORNER_REFINEMENT_ITERATIONS = 18
        const val CORNER_REFINEMENT_EPSILON = 0.025
        const val DOCUMENT_CORNER_COUNT = 4
        const val CORNER_VALUE_COUNT = 8
        const val MINIMUM_OUTPUT_DIMENSION = 96
        const val PREVIEW_JPEG_QUALITY = 88
        const val THUMBNAIL_JPEG_QUALITY = 82
        const val OUTPUT_JPEG_QUALITY = 92
        const val NANOSECONDS_PER_MILLISECOND = 1_000_000.0
        const val MINIMUM_PERSPECTIVE_AREA_RATIO = 0.012
        const val MINIMUM_OPPOSITE_SIDE_RATIO = 0.10
        const val MINIMUM_HOMOGRAPHY_DETERMINANT = 0.00000001
        const val MAXIMUM_HOMOGRAPHY_CONDITION = 100000000.0
        const val SECOND_PASS_MAXIMUM_DIMENSION = 1600
        const val SECOND_PASS_MINIMUM_EDGE_LEVEL = 28.0
        const val SECOND_PASS_GRADIENT_WEIGHT = 0.72
        const val SECOND_PASS_SEARCH_RATIO = 0.035
        const val MINIMUM_SECOND_PASS_SEARCH = 8
        const val MAXIMUM_SECOND_PASS_SEARCH = 56
        const val SECOND_PASS_SAMPLE_MARGIN = 0.08
        const val MINIMUM_SECOND_PASS_CONTINUITY = 0.34
        const val MINIMUM_SECOND_PASS_COVERAGE = 0.48
        const val MINIMUM_SECOND_PASS_GAIN = 0.055
        const val SECOND_PASS_STRENGTH_WEIGHT = 0.34
        const val SECOND_PASS_COVERAGE_WEIGHT = 0.28
        const val SECOND_PASS_CONTINUITY_WEIGHT = 0.38
        const val MINIMUM_SECOND_PASS_RETAINED_AREA = 0.90
        const val MAXIMUM_SECOND_PASS_MOVEMENT_RATIO = 0.045
        const val EXPORT_REFINEMENT_MAXIMUM_DIMENSION = 1600
        const val EXPORT_CANNY_LOW_THRESHOLD = 42.0
        const val EXPORT_CANNY_HIGH_THRESHOLD = 126.0
        const val EXPORT_GRADIENT_WEIGHT = 0.72
        const val EXPORT_CANNY_WEIGHT = 0.28
        const val EXPORT_EDGE_SEARCH_RATIO = 0.045
        const val LIVE_EDGE_SEARCH_RATIO = 0.025
        const val MINIMUM_EXPORT_EDGE_SEARCH = 8
        const val MAXIMUM_EXPORT_EDGE_SEARCH = 72
        const val MAXIMUM_LIVE_EDGE_SEARCH = 20
        const val FULL_RESOLUTION_EDGE_SEARCH_RATIO = 0.018
        const val MINIMUM_FULL_RESOLUTION_EDGE_SEARCH = 16
        const val MAXIMUM_FULL_RESOLUTION_EDGE_SEARCH = 96
        const val FULL_RESOLUTION_ROI_PADDING = 4
        const val FULL_RESOLUTION_CANNY_CONTRAST_SCALE = 3.0
        const val FULL_RESOLUTION_CANNY_MINIMUM = 54.0
        const val FULL_RESOLUTION_CANNY_MAXIMUM = 196.0
        const val FULL_RESOLUTION_SUBPIXEL_MARGIN = 8.0
        const val FULL_RESOLUTION_SUBPIXEL_WINDOW = 5.0
        const val FULL_RESOLUTION_SUBPIXEL_ITERATIONS = 20
        const val FULL_RESOLUTION_SUBPIXEL_EPSILON = 0.01
        const val MAXIMUM_FULL_RESOLUTION_SUBPIXEL_MOVEMENT = 2.5
        const val MAXIMUM_CORNER_MOVEMENT_MULTIPLIER = 2.4
        const val EXPORT_EDGE_DISTANCE_PENALTY = 0.22
        const val MINIMUM_EXPORT_EDGE_SUPPORT = 0.18
        const val HIGH_EXPORT_EDGE_SUPPORT = 0.34
        const val MINIMUM_EXPORT_EDGE_GAIN = 0.02
        const val EXPORT_SAFETY_PADDING_RATIO = 0.0007
        const val MINIMUM_EXPORT_SAFETY_PADDING = 1.0
        const val MAXIMUM_EXPORT_SAFETY_PADDING = 4.0
        const val MAXIMUM_EXPORT_PADDING_SCALE = 1.012
        const val EXPORT_EDGE_SAMPLE_SPACING = 7.0
        const val MINIMUM_EXPORT_EDGE_SAMPLES = 32
        const val MAXIMUM_EXPORT_EDGE_SAMPLES = 112
        const val EXPORT_EDGE_SAMPLE_MARGIN = 0.08
        const val EXPORT_EDGE_SUPPORTED_VALUE = 34.0
        const val EXPORT_EDGE_AVERAGE_WEIGHT = 0.38
        const val EXPORT_EDGE_COVERAGE_WEIGHT = 0.34
        const val EXPORT_EDGE_POLARITY_WEIGHT = 0.38
        const val EXPORT_REVERSE_POLARITY_PENALTY = 0.22
        const val EXPORT_POLARITY_SAMPLE_DISTANCE = 5.0
        const val EXPORT_POLARITY_NORMALIZER = 72.0
        const val MINIMUM_EXPORT_PAPER_POLARITY = 0.035
        const val HIGH_EXPORT_EDGE_COVERAGE = 0.62
        const val EXPORT_EDGE_FIT_SAMPLE_SPACING = 9.0
        const val MINIMUM_EXPORT_EDGE_FIT_SAMPLES = 18
        const val MAXIMUM_EXPORT_EDGE_FIT_SAMPLES = 112
        const val EXPORT_LOCAL_EDGE_FIT_RADIUS = 5
        const val MINIMUM_EXPORT_EDGE_FIT_VALUE = 28.0
        const val MINIMUM_EXPORT_EDGE_FIT_TOLERANCE = 1.5
        const val EXPORT_MAD_MULTIPLIER = 2.8
        const val MINIMUM_EXPORT_EDGE_FIT_COVERAGE = 0.32
        const val MINIMUM_PARABOLIC_DENOMINATOR = 0.000001
        const val MINIMUM_LINE_INTERSECTION_DENOMINATOR = 0.000001
        const val HOUGH_LINE_THRESHOLD = 42
        const val MINIMUM_HOUGH_LINE_LENGTH_RATIO = 0.22
        const val MAXIMUM_HOUGH_LINE_GAP_RATIO = 0.035
        const val MINIMUM_HOUGH_SEGMENT_COUNT = 4
        const val HOUGH_ANGLE_BIN_COUNT = 36
        val HOUGH_PERPENDICULAR_TOLERANCE = Math.toRadians(24.0)
        val HOUGH_FAMILY_TOLERANCE = Math.toRadians(14.0)
        const val MINIMUM_HOUGH_FAMILY_SIZE = 2
        const val MINIMUM_HOUGH_BOUNDARY_SEPARATION = 0.18
        const val HOUGH_FRAME_PADDING_RATIO = 0.08
        const val MINIMUM_RELAXED_RECTANGULAR_FILL = 0.40
        val APPROXIMATION_RATIOS = doubleArrayOf(0.012, 0.018, 0.024, 0.032, 0.042, 0.055)

        @Volatile
        private var openCvInitialized = false

        internal fun ensureOpenCv() {
            if (openCvInitialized) return
            synchronized(DocumentVisionProcessor::class.java) {
                if (openCvInitialized) return
                check(OpenCVLoader.initLocal()) { "OpenCV initialization failed." }
                Core.setUseOptimized(true)
                openCvInitialized = true
            }
        }
    }
}
