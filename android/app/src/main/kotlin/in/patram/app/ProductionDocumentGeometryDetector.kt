package `in`.patram.app

import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfInt
import org.opencv.core.MatOfDouble
import org.opencv.core.MatOfPoint
import org.opencv.core.MatOfPoint2f
import org.opencv.core.Point
import org.opencv.core.Rect
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.core.TermCriteria
import org.opencv.imgproc.Imgproc

internal data class ProductionGeometryCandidate(
    val corners: List<Point>,
    val score: Double,
    val edgeStrength: Double,
    val textDensity: Double,
    val contourCompleteness: Double,
    val aspectRatioScore: Double,
    val cornerAngleScore: Double,
    val fourCornerConfidence: Double,
    val rectangularity: Double,
    val convexity: Double,
    val borderContinuity: Double,
    val paperProbability: Double,
    val marginQuietness: Double,
    val temporalStability: Double,
    val areaRatio: Double,
    val accepted: Boolean,
    val rejectionReason: String?,
    val confidences: GeometryConfidences,
)

/** Independent heuristic quality measurements, not calibrated probabilities. */
internal data class GeometryConfidences(
    val paper: Double = 0.0,
    val geometry: Double = 0.0,
    val corner: Double = 0.0,
    val perspective: Double = 0.0,
    val edge: Double = 0.0,
    val failureReasons: List<String> = emptyList(),
) {
    fun toMap(): Map<String, Any> = mapOf(
        "paperConfidence" to (paper.coerceIn(0.0, 1.0) * 100.0),
        "geometryConfidence" to (geometry.coerceIn(0.0, 1.0) * 100.0),
        "cornerConfidence" to (corner.coerceIn(0.0, 1.0) * 100.0),
        "perspectiveConfidence" to (perspective.coerceIn(0.0, 1.0) * 100.0),
        "edgeConfidence" to (edge.coerceIn(0.0, 1.0) * 100.0),
        "failureReasons" to failureReasons,
    )
}

internal data class ProductionGeometryAnalysis(
    val selected: ProductionGeometryCandidate?,
    val candidates: List<ProductionGeometryCandidate>,
    val imageSize: Size,
    val confidences: GeometryConfidences,
    val debugArtifacts: GeometryDebugArtifacts? = null,
)

internal data class GeometryDebugArtifacts(
    val illumination: Mat,
    val edgeMap: Mat,
    val paperMask: Mat,
    val candidateContours: Mat,
    val winningPolygon: Mat,
) {
    fun release() {
        winningPolygon.release()
        candidateContours.release()
        paperMask.release()
        edgeMap.release()
        illumination.release()
    }
}

/**
 * Production page detector based on page-scale paper masks and geometric cues.
 * Area contributes only one bounded score term after the page-size rejection gate.
 */
internal class ScannerGeometryEngineV3 {
    private var previousAcceptedCorners: List<Point>? = null

    @Synchronized
    fun detect(
        gray: Mat,
        color: Mat?,
        tuning: DocumentDetectionTuning,
        collectDebugArtifacts: Boolean = false,
    ): ProductionGeometryAnalysis {
        require(!gray.empty())
        val reducedGray = boundedResize(gray, MAXIMUM_ANALYSIS_DIMENSION)
        val reducedColor = color?.let { input ->
            if (input.size() == reducedGray.size()) input else Mat().also { output ->
                Imgproc.resize(
                    input,
                    output,
                    reducedGray.size(),
                    0.0,
                    0.0,
                    Imgproc.INTER_AREA,
                )
            }
        }
        val denoised = Mat()
        val illumination = Mat()
        val normalized = Mat()
        val adaptiveGray = Mat()
        val gradientX = Mat()
        val gradientY = Mat()
        val absoluteX = Mat()
        val absoluteY = Mat()
        val gradient = Mat()
        val canny = Mat()
        val sobelEdges = Mat()
        val fusedEdges = Mat()
        val supportedEdges = Mat()
        val textMask = Mat()
        val paperMask = Mat()
        val paperLikelihood = Mat()
        val cornerResponse = Mat()
        val paperBoundary = Mat()
        val closeKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_RECT,
            Size(EDGE_CLOSE_KERNEL, EDGE_CLOSE_KERNEL),
        )
        val supportKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_RECT,
            Size(EDGE_SUPPORT_KERNEL, EDGE_SUPPORT_KERNEL),
        )
        val clahe = Imgproc.createCLAHE(
            ADAPTIVE_NORMALIZATION_CLIP,
            Size(ADAPTIVE_NORMALIZATION_GRID, ADAPTIVE_NORMALIZATION_GRID),
        )
        return try {
            Imgproc.medianBlur(reducedGray, denoised, DENOISE_KERNEL)
            estimateIllumination(denoised, illumination)
            normalizeIllumination(denoised, illumination, normalized)
            clahe.apply(normalized, adaptiveGray)

            Imgproc.Sobel(adaptiveGray, gradientX, CvType.CV_16S, 1, 0, 3)
            Imgproc.Sobel(adaptiveGray, gradientY, CvType.CV_16S, 0, 1, 3)
            Core.convertScaleAbs(gradientX, absoluteX)
            Core.convertScaleAbs(gradientY, absoluteY)
            Core.addWeighted(absoluteX, 0.5, absoluteY, 0.5, 0.0, gradient)
            val dataDrivenEdgeLevel = otsuLevel(gradient)
            val highThreshold = (dataDrivenEdgeLevel * tuning.edgeThresholdScale)
                .coerceAtLeast(MINIMUM_DATA_DRIVEN_EDGE_LEVEL)
            Imgproc.Canny(
                adaptiveGray,
                canny,
                highThreshold * CANNY_LOW_FRACTION,
                highThreshold,
                3,
                true,
            )
            Imgproc.threshold(
                gradient,
                sobelEdges,
                dataDrivenEdgeLevel,
                255.0,
                Imgproc.THRESH_BINARY,
            )
            Core.bitwise_or(canny, sobelEdges, fusedEdges)
            Imgproc.morphologyEx(
                fusedEdges,
                fusedEdges,
                Imgproc.MORPH_CLOSE,
                closeKernel,
                Point(-1.0, -1.0),
                EDGE_CLOSE_ITERATIONS,
            )
            Imgproc.dilate(fusedEdges, supportedEdges, supportKernel)

            createTextMask(adaptiveGray, textMask)
            val segmentationReasons = createPaperMask(
                denoised, normalized, reducedColor, canny, paperLikelihood, paperMask,
            )
            Imgproc.cornerMinEigenVal(adaptiveGray, cornerResponse, 3, 3)
            Imgproc.morphologyEx(
                paperMask,
                paperBoundary,
                Imgproc.MORPH_GRADIENT,
                supportKernel,
            )
            // Paper masks propose polygons; they must not supply their own border evidence.
            // Keep supportedEdges image-derived for Hough proposals, validation and refinement.

            val proposals = buildList {
                addAll(contourCandidates(paperBoundary, CandidateSource.PAPER_BOUNDARY))
                addAll(contourCandidates(paperMask, CandidateSource.PAPER_CONTOUR))
                addAll(houghCandidates(supportedEdges))
            }.let { candidates ->
                deduplicateCandidates(candidates, reducedGray.size())
            }

            val assessed = proposals.mapNotNull { proposal ->
                assess(
                    proposal = proposal,
                    normalized = adaptiveGray,
                    gradient = gradient,
                    supportedEdges = supportedEdges,
                    textMask = textMask,
                    paperMask = paperMask,
                    paperLikelihood = paperLikelihood,
                    cornerResponse = cornerResponse,
                    illumination = illumination,
                )
            }.sortedByDescending(ProductionGeometryCandidate::score)

            val selected = assessed.firstOrNull { candidate -> candidate.accepted }
                ?.let { candidate ->
                    val refined = refineCandidate(
                        candidate.corners,
                        adaptiveGray,
                        gradient,
                        supportedEdges,
                    )
                    val reassessed = assess(
                        proposal = GeometryProposal(
                            corners = refined,
                            convexity = candidate.convexity,
                            source = CandidateSource.REFINED,
                        ),
                        normalized = adaptiveGray,
                        gradient = gradient,
                        supportedEdges = supportedEdges,
                        textMask = textMask,
                        paperMask = paperMask,
                        paperLikelihood = paperLikelihood,
                        cornerResponse = cornerResponse,
                        illumination = illumination,
                    )
                    // A failed snap must not replace a polygon that passed all gates.
                    reassessed?.takeIf(ProductionGeometryCandidate::accepted) ?: candidate
                }
            selected?.let { accepted ->
                val width = max(1.0, reducedGray.cols() - 1.0)
                val height = max(1.0, reducedGray.rows() - 1.0)
                previousAcceptedCorners = accepted.corners.map { point ->
                    Point(point.x / width, point.y / height)
                }
            }
            val debugArtifacts = if (collectDebugArtifacts) {
                createDebugArtifacts(
                    gray = adaptiveGray,
                    color = reducedColor,
                    illumination = illumination,
                    edgeMap = fusedEdges,
                    paperMask = paperMask,
                    candidates = assessed,
                    selected = selected,
                )
            } else {
                null
            }
            val measurement = (selected ?: assessed.firstOrNull())?.confidences
                ?: GeometryConfidences()
            val reasons = (measurement.failureReasons +
                if (selected == null) segmentationReasons else emptyList()).distinct()
            ProductionGeometryAnalysis(
                selected = selected,
                candidates = assessed.take(MAXIMUM_DIAGNOSTIC_CANDIDATES),
                imageSize = reducedGray.size(),
                confidences = measurement.copy(failureReasons = reasons.ifEmpty {
                    if (selected == null) listOf("No supported page polygon") else emptyList()
                }),
                debugArtifacts = debugArtifacts,
            )
        } finally {
            clahe.collectGarbage()
            supportKernel.release()
            closeKernel.release()
            cornerResponse.release()
            paperLikelihood.release()
            paperBoundary.release()
            paperMask.release()
            textMask.release()
            supportedEdges.release()
            fusedEdges.release()
            sobelEdges.release()
            canny.release()
            gradient.release()
            absoluteY.release()
            absoluteX.release()
            gradientY.release()
            gradientX.release()
            adaptiveGray.release()
            normalized.release()
            illumination.release()
            denoised.release()
            if (reducedColor != null && reducedColor !== color) reducedColor.release()
            if (reducedGray !== gray) reducedGray.release()
        }
    }

    private fun createDebugArtifacts(
        gray: Mat,
        color: Mat?,
        illumination: Mat,
        edgeMap: Mat,
        paperMask: Mat,
        candidates: List<ProductionGeometryCandidate>,
        selected: ProductionGeometryCandidate?,
    ): GeometryDebugArtifacts {
        val base = if (color != null) {
            color.clone()
        } else {
            Mat().also { output -> Imgproc.cvtColor(gray, output, Imgproc.COLOR_GRAY2BGR) }
        }
        val candidateOverlay = base.clone()
        val winningOverlay = base.clone()
        try {
            candidates.forEach { candidate ->
                val polygon = MatOfPoint(*candidate.corners.toTypedArray())
                try {
                    Imgproc.polylines(
                        candidateOverlay,
                        listOf(polygon),
                        true,
                        if (candidate.accepted) {
                            Scalar(38.0, 174.0, 96.0)
                        } else {
                            Scalar(40.0, 128.0, 236.0)
                        },
                        DEBUG_CANDIDATE_STROKE,
                        Imgproc.LINE_AA,
                    )
                } finally {
                    polygon.release()
                }
            }
            selected?.let { winner ->
                val polygon = MatOfPoint(*winner.corners.toTypedArray())
                try {
                    Imgproc.polylines(
                        winningOverlay,
                        listOf(polygon),
                        true,
                        Scalar(46.0, 224.0, 112.0),
                        DEBUG_WINNER_STROKE,
                        Imgproc.LINE_AA,
                    )
                    winner.corners.forEach { corner ->
                        Imgproc.circle(
                            winningOverlay,
                            corner,
                            DEBUG_CORNER_RADIUS,
                            Scalar(255.0, 255.0, 255.0),
                            -1,
                            Imgproc.LINE_AA,
                        )
                    }
                } finally {
                    polygon.release()
                }
            }
            return GeometryDebugArtifacts(
                illumination = illumination.clone(),
                edgeMap = edgeMap.clone(),
                paperMask = paperMask.clone(),
                candidateContours = candidateOverlay,
                winningPolygon = winningOverlay,
            )
        } catch (error: Throwable) {
            winningOverlay.release()
            candidateOverlay.release()
            throw error
        } finally {
            base.release()
        }
    }

    private fun estimateIllumination(gray: Mat, destination: Mat) {
        val closed = Mat()
        val kernelSize = ((min(gray.cols(), gray.rows()) / ILLUMINATION_KERNEL_DIVISOR)
            .coerceIn(MINIMUM_ILLUMINATION_KERNEL, MAXIMUM_ILLUMINATION_KERNEL)) or 1
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(kernelSize.toDouble(), kernelSize.toDouble()),
        )
        try {
            Imgproc.morphologyEx(gray, closed, Imgproc.MORPH_CLOSE, kernel)
            Imgproc.GaussianBlur(
                closed,
                destination,
                Size(0.0, 0.0),
                ILLUMINATION_BLUR_SIGMA,
            )
        } finally {
            kernel.release()
            closed.release()
        }
    }

    private fun normalizeIllumination(
        gray: Mat,
        illumination: Mat,
        destination: Mat,
    ) {
        val safeIllumination = illumination.clone()
        try {
            Core.max(safeIllumination, Scalar.all(1.0), safeIllumination)
            Core.divide(gray, safeIllumination, destination, NORMALIZED_PAPER_VALUE)
        } finally {
            safeIllumination.release()
        }
    }

    private fun createTextMask(gray: Mat, destination: Mat) {
        val blockSize = ((min(gray.cols(), gray.rows()) / TEXT_WINDOW_DIVISOR)
            .coerceIn(MINIMUM_TEXT_WINDOW, MAXIMUM_TEXT_WINDOW)) or 1
        val closeKernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_CROSS,
            Size(TEXT_CLOSE_KERNEL, TEXT_CLOSE_KERNEL),
        )
        try {
            Imgproc.adaptiveThreshold(
                gray,
                destination,
                255.0,
                Imgproc.ADAPTIVE_THRESH_GAUSSIAN_C,
                Imgproc.THRESH_BINARY_INV,
                blockSize,
                TEXT_ADAPTIVE_BIAS,
            )
            Imgproc.morphologyEx(
                destination,
                destination,
                Imgproc.MORPH_CLOSE,
                closeKernel,
            )
        } finally {
            closeKernel.release()
        }
    }

    private fun createPaperMask(
        gray: Mat,
        normalized: Mat,
        color: Mat?,
        edges: Mat,
        likelihood: Mat,
        destination: Mat,
    ): List<String> {
        val hsv = Mat()
        val lab = Mat()
        val adaptive = Mat()
        val barriers = Mat()
        val grown = Mat()
        val outside = Mat()
        val inverse = Mat()
        val kernel = Imgproc.getStructuringElement(
            Imgproc.MORPH_ELLIPSE,
            Size(5.0, 5.0),
        )
        return try {
            if (color != null) {
                Imgproc.cvtColor(color, hsv, Imgproc.COLOR_BGR2HSV)
                Imgproc.cvtColor(color, lab, Imgproc.COLOR_BGR2Lab)
            }
            val window = ((min(gray.cols(), gray.rows()) / 7).coerceIn(51, 151)) or 1
            Imgproc.adaptiveThreshold(
                normalized,
                adaptive,
                255.0,
                Imgproc.ADAPTIVE_THRESH_GAUSSIAN_C,
                Imgproc.THRESH_BINARY,
                window,
                7.0,
            )
            // Close only small gaps in observed edges. These barriers never become
            // validation evidence, nor may reconstruction cross them.
            Imgproc.morphologyEx(edges, barriers, Imgproc.MORPH_CLOSE, kernel)
            val count = gray.rows() * gray.cols()
            val grayBytes = ByteArray(count).also { gray.get(0, 0, it) }
            val normalBytes = ByteArray(count).also { normalized.get(0, 0, it) }
            val adaptiveBytes = ByteArray(count).also { adaptive.get(0, 0, it) }
            val edgeBytes = ByteArray(count).also { barriers.get(0, 0, it) }
            val hsvBytes = if (color == null) null else ByteArray(count * 3).also {
                hsv.get(0, 0, it)
            }
            val labBytes = if (color == null) null else ByteArray(count * 3).also {
                lab.get(0, 0, it)
            }
            val probabilities = ByteArray(count)
            val allowed = ByteArray(count)
            val seeds = ByteArray(count)
            for (index in 0 until count) {
                val brightness = ((unsigned(grayBytes[index]) - 35.0) / 170.0)
                    .coerceIn(0.0, 1.0)
                val localWhite = ((unsigned(normalBytes[index]) - 160.0) / 76.0)
                    .coerceIn(0.0, 1.0)
                val adaptiveWhite = if (adaptiveBytes[index] != 0.toByte()) 1.0 else 0.0
                val appearance = if (hsvBytes != null && labBytes != null) {
                    val offset = index * 3
                    val saturation = unsigned(hsvBytes[offset + 1])
                    val value = unsigned(hsvBytes[offset + 2])
                    val lightness = unsigned(labBytes[offset])
                    val chroma = hypot(
                        unsigned(labBytes[offset + 1]) - 128.0,
                        unsigned(labBytes[offset + 2]) - 128.0,
                    )
                    val hsvPaper = (1.0 - saturation / 110.0).coerceIn(0.0, 1.0) *
                        ((value - 35.0) / 170.0).coerceIn(0.0, 1.0)
                    val labPaper = (1.0 - chroma / 48.0).coerceIn(0.0, 1.0) *
                        ((lightness - 40.0) / 160.0).coerceIn(0.0, 1.0)
                    // Agreement suppresses bright, saturated desks without assuming a hue.
                    sqrt(hsvPaper * labPaper)
                } else {
                    brightness // Live luminance frames have no color channels.
                }
                val probability = 0.65 * appearance + 0.25 * localWhite +
                    0.10 * adaptiveWhite
                probabilities[index] = (probability * 255.0).roundToInt().toByte()
                if (probability >= PAPER_GROWTH_LIKELIHOOD && edgeBytes[index] == 0.toByte()) {
                    allowed[index] = 255.toByte()
                    if (probability >= PAPER_SEED_LIKELIHOOD && adaptiveWhite > 0.0) {
                        seeds[index] = 255.toByte()
                    }
                }
            }
            likelihood.create(gray.size(), CvType.CV_8UC1)
            likelihood.put(0, 0, probabilities)
            // Geodesic dilation to convergence (4-connected queue), not a fixed
            // number of close/open operations. Every grown pixel is mask-constrained.
            val reconstructed = reconstruct(seeds, allowed, gray.cols(), gray.rows())
            val borderConnected = reconstruct(
                borderSeeds(reconstructed, gray.cols(), gray.rows()),
                reconstructed, gray.cols(), gray.rows(),
            )
            var removed = 0
            for (index in 0 until count) {
                if (borderConnected[index] != 0.toByte()) {
                    reconstructed[index] = 0
                    removed++
                }
            }
            grown.create(gray.size(), CvType.CV_8UC1)
            grown.put(0, 0, reconstructed)
            // Flood the complement from all four image borders to fill enclosed
            // text/glare holes, without filling exterior background gaps.
            Core.bitwise_not(grown, inverse)
            val inverseBytes = ByteArray(count).also { inverse.get(0, 0, it) }
            val exterior = reconstruct(
                borderSeeds(inverseBytes, gray.cols(), gray.rows()),
                inverseBytes, gray.cols(), gray.rows(),
            )
            outside.create(gray.size(), CvType.CV_8UC1)
            outside.put(0, 0, exterior)
            Core.bitwise_not(outside, grown)
            retainPageSizedComponents(grown, destination)
            if (Core.countNonZero(destination) > 0) emptyList() else buildList {
                if (removed > count * 0.20) add("Background merged")
                if (removed > 0) add("Border touching")
                if (Core.countNonZero(edges) < count * 0.002) add("Blank page region")
                val mean = grayBytes.sumOf { unsigned(it).toDouble() } / count
                val variance = grayBytes.sumOf {
                    val difference = unsigned(it) - mean
                    difference * difference
                } / count
                if (sqrt(variance) < 12.0) add("Low contrast")
            }
        } finally {
            kernel.release()
            inverse.release()
            outside.release()
            grown.release()
            barriers.release()
            adaptive.release()
            lab.release()
            hsv.release()
        }
    }

    private fun unsigned(value: Byte): Int = value.toInt() and 255

    private fun borderSeeds(mask: ByteArray, width: Int, height: Int): ByteArray {
        val seeds = ByteArray(mask.size)
        for (x in 0 until width) {
            seeds[x] = mask[x]
            val bottom = (height - 1) * width + x
            seeds[bottom] = mask[bottom]
        }
        for (y in 0 until height) {
            val left = y * width
            seeds[left] = mask[left]
            seeds[left + width - 1] = mask[left + width - 1]
        }
        return seeds
    }

    private fun reconstruct(
        seeds: ByteArray, mask: ByteArray, width: Int, height: Int,
    ): ByteArray {
        val result = ByteArray(width * height)
        val queue = IntArray(result.size)
        var head = 0
        var tail = 0
        fun enqueue(index: Int) {
            if (mask[index] != 0.toByte() && result[index] == 0.toByte()) {
                result[index] = 255.toByte()
                queue[tail++] = index
            }
        }
        for (index in seeds.indices) if (seeds[index] != 0.toByte()) enqueue(index)
        while (head < tail) {
            val index = queue[head++]
            val x = index % width
            if (x > 0) enqueue(index - 1)
            if (x + 1 < width) enqueue(index + 1)
            if (index >= width) enqueue(index - width)
            if (index + width < result.size) enqueue(index + width)
        }
        return result
    }

    private fun retainPageSizedComponents(source: Mat, destination: Mat) {
        val input = source.clone()
        val labels = Mat()
        val stats = Mat()
        val centroids = Mat()
        val component = Mat()
        val contourInput = Mat()
        val hierarchy = Mat()
        try {
            val componentCount = Imgproc.connectedComponentsWithStats(
                input,
                labels,
                stats,
                centroids,
                8,
                CvType.CV_32S,
            )
            destination.create(input.rows(), input.cols(), CvType.CV_8UC1)
            destination.setTo(Scalar.all(0.0))
            val imageArea = input.cols().toDouble() * input.rows()
            // Keep one page component; do not union separate bright surfaces.
            val orderedLabels = (1 until componentCount).sortedByDescending { label ->
                stat(stats, label, Imgproc.CC_STAT_AREA)
            }
            for (label in orderedLabels) {
                val x = stat(stats, label, Imgproc.CC_STAT_LEFT)
                val y = stat(stats, label, Imgproc.CC_STAT_TOP)
                val width = stat(stats, label, Imgproc.CC_STAT_WIDTH)
                val height = stat(stats, label, Imgproc.CC_STAT_HEIGHT)
                val componentPixels = stat(stats, label, Imgproc.CC_STAT_AREA)
                val boundingAreaRatio = width.toDouble() * height / imageArea
                val componentAreaRatio = componentPixels / imageArea
                if (
                    componentAreaRatio < MINIMUM_CANDIDATE_AREA_RATIO ||
                    boundingAreaRatio < MINIMUM_CANDIDATE_AREA_RATIO ||
                    touchesFrameBounds(x, y, width, height, input.size())
                ) {
                    continue
                }

                Core.compare(labels, Scalar.all(label.toDouble()), component, Core.CMP_EQ)
                component.copyTo(contourInput)
                val contours = mutableListOf<MatOfPoint>()
                try {
                    Imgproc.findContours(
                        contourInput,
                        contours,
                        hierarchy,
                        Imgproc.RETR_EXTERNAL,
                        Imgproc.CHAIN_APPROX_SIMPLE,
                    )
                    val largest = contours.maxByOrNull { contour ->
                        abs(Imgproc.contourArea(contour))
                    }
                    if (largest != null) {
                        val hullIndices = MatOfInt()
                        try {
                            Imgproc.convexHull(largest, hullIndices)
                            val contourPoints = largest.toArray()
                            val hullPoints = hullIndices.toArray().map { index ->
                                contourPoints[index]
                            }
                            if (hullPoints.size >= DOCUMENT_CORNER_COUNT) {
                                val hull = MatOfPoint(*hullPoints.toTypedArray())
                                try {
                                    Imgproc.fillConvexPoly(
                                        destination,
                                        hull,
                                        Scalar.all(255.0),
                                        Imgproc.LINE_8,
                                    )
                                } finally {
                                    hull.release()
                                }
                            }
                        } finally {
                            hullIndices.release()
                        }
                    }
                } finally {
                    contours.forEach(MatOfPoint::release)
                }
                if (Core.countNonZero(destination) > 0) break
            }
        } finally {
            hierarchy.release()
            contourInput.release()
            component.release()
            centroids.release()
            stats.release()
            labels.release()
            input.release()
        }
    }

    private fun touchesFrameBounds(
        x: Int,
        y: Int,
        width: Int,
        height: Int,
        imageSize: Size,
    ): Boolean {
        val margin = max(
            MINIMUM_FRAME_EXCLUSION_PIXELS.toDouble(),
            min(imageSize.width, imageSize.height) * FRAME_EXCLUSION_RATIO,
        )
        return x <= margin ||
            y <= margin ||
            x + width >= imageSize.width - margin ||
            y + height >= imageSize.height - margin
    }

    private fun contourCandidates(
        mask: Mat,
        source: CandidateSource,
    ): List<GeometryProposal> {
        val input = mask.clone()
        val hierarchy = Mat()
        val contours = mutableListOf<MatOfPoint>()
        return try {
            Imgproc.findContours(
                input,
                contours,
                hierarchy,
                Imgproc.RETR_EXTERNAL,
                Imgproc.CHAIN_APPROX_SIMPLE,
            )
            contours.flatMap { contour -> proposalsFromContour(contour, source) }
        } finally {
            contours.forEach(Mat::release)
            hierarchy.release()
            input.release()
        }
    }

    private fun connectedComponentCandidates(edgeMask: Mat): List<GeometryProposal> {
        val labels = Mat()
        val stats = Mat()
        val centroids = Mat()
        val output = mutableListOf<GeometryProposal>()
        try {
            val count = Imgproc.connectedComponentsWithStats(
                edgeMask,
                labels,
                stats,
                centroids,
                8,
                CvType.CV_32S,
            )
            val imageArea = edgeMask.cols().toDouble() * edgeMask.rows()
            for (label in 1 until count) {
                val componentPixels = stat(stats, label, Imgproc.CC_STAT_AREA)
                val x = stat(stats, label, Imgproc.CC_STAT_LEFT)
                val y = stat(stats, label, Imgproc.CC_STAT_TOP)
                val width = stat(stats, label, Imgproc.CC_STAT_WIDTH)
                val height = stat(stats, label, Imgproc.CC_STAT_HEIGHT)
                if (
                    componentPixels < imageArea * MINIMUM_COMPONENT_PIXEL_RATIO ||
                    width * height < imageArea * MINIMUM_CANDIDATE_AREA_RATIO ||
                    width < MINIMUM_COMPONENT_DIMENSION ||
                    height < MINIMUM_COMPONENT_DIMENSION
                ) {
                    continue
                }
                val region = edgeMask.submat(Rect(x, y, width, height))
                val input = region.clone()
                val hierarchy = Mat()
                val contours = mutableListOf<MatOfPoint>()
                try {
                    Imgproc.findContours(
                        input,
                        contours,
                        hierarchy,
                        Imgproc.RETR_EXTERNAL,
                        Imgproc.CHAIN_APPROX_SIMPLE,
                    )
                    contours.forEach { contour ->
                        val translated = MatOfPoint(
                            *contour.toArray().map { point ->
                                Point(point.x + x, point.y + y)
                            }.toTypedArray(),
                        )
                        try {
                            output.addAll(
                                proposalsFromContour(
                                    translated,
                                    CandidateSource.CONNECTED_COMPONENT,
                                ),
                            )
                        } finally {
                            translated.release()
                        }
                    }
                } finally {
                    contours.forEach(Mat::release)
                    hierarchy.release()
                    input.release()
                    region.release()
                }
            }
            return output
        } finally {
            centroids.release()
            stats.release()
            labels.release()
        }
    }

    private fun proposalsFromContour(
        contour: MatOfPoint,
        source: CandidateSource,
    ): List<GeometryProposal> {
        if (contour.total() < DOCUMENT_CORNER_COUNT) return emptyList()
        val contourArea = abs(Imgproc.contourArea(contour))
        if (contourArea <= 0.0) return emptyList()
        val hullIndices = MatOfInt()
        val hullCurve: MatOfPoint2f
        val convexity: Double
        try {
            Imgproc.convexHull(contour, hullIndices)
            val contourPoints = contour.toArray()
            val hullPoints = hullIndices.toArray().map { index -> contourPoints[index] }
            if (hullPoints.size < DOCUMENT_CORNER_COUNT) return emptyList()
            val hull = MatOfPoint(*hullPoints.toTypedArray())
            val hullArea = try {
                abs(Imgproc.contourArea(hull))
            } finally {
                hull.release()
            }
            if (hullArea <= 0.0) return emptyList()
            convexity = (contourArea / hullArea).coerceIn(0.0, 1.0)
            hullCurve = MatOfPoint2f(*hullPoints.toTypedArray())
        } finally {
            hullIndices.release()
        }
        return try {
            val perimeter = Imgproc.arcLength(hullCurve, true)
            val output = mutableListOf<GeometryProposal>()
            for (ratio in CONTOUR_APPROXIMATION_RATIOS) {
                val polygon = MatOfPoint2f()
                try {
                    Imgproc.approxPolyDP(hullCurve, polygon, perimeter * ratio, true)
                    if (polygon.total() != DOCUMENT_CORNER_COUNT.toLong()) continue
                    orderedCorners(polygon.toArray().toList())?.let { corners ->
                        output.add(GeometryProposal(corners, convexity, source))
                    }
                } finally {
                    polygon.release()
                }
            }
            output
        } finally {
            hullCurve.release()
        }
    }

    private fun houghCandidates(edgeMask: Mat): List<GeometryProposal> {
        val lines = Mat()
        try {
            val minimumDimension = min(edgeMask.cols(), edgeMask.rows()).toDouble()
            Imgproc.HoughLinesP(
                edgeMask,
                lines,
                1.0,
                Math.PI / HOUGH_ANGLE_RESOLUTION,
                (minimumDimension * HOUGH_VOTE_RATIO).toInt().coerceAtLeast(24),
                minimumDimension * HOUGH_MINIMUM_LINE_RATIO,
                minimumDimension * HOUGH_MAXIMUM_GAP_RATIO,
            )
            val segments = buildList {
                for (row in 0 until lines.rows()) {
                    val values = lines.get(row, 0) ?: continue
                    if (values.size < 4) continue
                    val start = Point(values[0], values[1])
                    val end = Point(values[2], values[3])
                    val length = distance(start, end)
                    if (length < minimumDimension * HOUGH_MINIMUM_LINE_RATIO) continue
                    add(GeometryLine.from(start, end))
                }
            }
            if (segments.size < MINIMUM_HOUGH_SEGMENTS) return emptyList()
            val dominantAngle = dominantOrientation(segments)
            val perpendicularAngle = normalizeOrientation(dominantAngle + (Math.PI / 2.0))
            val firstFamily = familyLines(segments, dominantAngle, edgeMask.size())
            val secondFamily = familyLines(segments, perpendicularAngle, edgeMask.size())
            if (firstFamily.size < 2 || secondFamily.size < 2) return emptyList()
            val output = mutableListOf<GeometryProposal>()
            for (firstIndex in 0 until firstFamily.lastIndex) {
                for (secondIndex in firstIndex + 1 until firstFamily.size) {
                    val first = firstFamily[firstIndex]
                    val second = firstFamily[secondIndex]
                    if (abs(first.position - second.position) <
                        minimumDimension * HOUGH_MINIMUM_PAIR_SEPARATION
                    ) {
                        continue
                    }
                    for (thirdIndex in 0 until secondFamily.lastIndex) {
                        for (fourthIndex in thirdIndex + 1 until secondFamily.size) {
                            val third = secondFamily[thirdIndex]
                            val fourth = secondFamily[fourthIndex]
                            if (abs(third.position - fourth.position) <
                                minimumDimension * HOUGH_MINIMUM_PAIR_SEPARATION
                            ) {
                                continue
                            }
                            val intersections = listOfNotNull(
                                lineIntersection(first, third),
                                lineIntersection(first, fourth),
                                lineIntersection(second, fourth),
                                lineIntersection(second, third),
                            )
                            if (intersections.size != DOCUMENT_CORNER_COUNT) continue
                            orderedCorners(intersections)?.let { corners ->
                                output.add(
                                    GeometryProposal(
                                        corners = corners,
                                        convexity = 1.0,
                                        source = CandidateSource.HOUGH_LINES,
                                    ),
                                )
                            }
                        }
                    }
                }
            }
            return output.take(MAXIMUM_HOUGH_CANDIDATES)
        } finally {
            lines.release()
        }
    }

    private fun dominantOrientation(lines: List<GeometryLine>): Double {
        val histogram = DoubleArray(HOUGH_ORIENTATION_BINS)
        lines.forEach { line ->
            val bin = ((line.angle / Math.PI) * HOUGH_ORIENTATION_BINS)
                .toInt().coerceIn(0, HOUGH_ORIENTATION_BINS - 1)
            histogram[bin] += line.length
        }
        val index = histogram.indices.maxBy { bin -> histogram[bin] }
        return ((index + 0.5) / HOUGH_ORIENTATION_BINS) * Math.PI
    }

    private fun familyLines(
        lines: List<GeometryLine>,
        familyAngle: Double,
        imageSize: Size,
    ): List<PositionedGeometryLine> {
        val center = Point(imageSize.width / 2.0, imageSize.height / 2.0)
        val referenceNormal = Point(-sin(familyAngle), cos(familyAngle))
        val positioned = lines.filter { line ->
            orientationDistance(line.angle, familyAngle) <= HOUGH_FAMILY_TOLERANCE
        }.map { line ->
            var a = line.a
            var b = line.b
            var c = line.c
            if ((a * referenceNormal.x) + (b * referenceNormal.y) < 0.0) {
                a = -a
                b = -b
                c = -c
            }
            PositionedGeometryLine(
                a = a,
                b = b,
                c = c,
                length = line.length,
                position = (a * center.x) + (b * center.y) + c,
            )
        }.sortedByDescending(PositionedGeometryLine::length)

        val minimumSpacing = min(imageSize.width, imageSize.height) *
            HOUGH_LINE_DEDUPLICATION_SPACING
        val unique = mutableListOf<PositionedGeometryLine>()
        positioned.forEach { line ->
            if (unique.none { existing ->
                    abs(existing.position - line.position) < minimumSpacing
                }
            ) {
                unique.add(line)
            }
        }
        return unique.take(MAXIMUM_LINES_PER_FAMILY).sortedBy { line -> line.position }
    }

    private fun assess(
        proposal: GeometryProposal,
        normalized: Mat,
        gradient: Mat,
        supportedEdges: Mat,
        textMask: Mat,
        paperMask: Mat,
        paperLikelihood: Mat,
        cornerResponse: Mat,
        illumination: Mat,
    ): ProductionGeometryCandidate? {
        val corners = orderedCorners(proposal.corners) ?: return null
        if (!isConvex(corners)) return null
        val imageArea = normalized.cols().toDouble() * normalized.rows()
        val areaRatio = polygonArea(corners) / max(1.0, imageArea)
        if (areaRatio !in MINIMUM_CANDIDATE_AREA_RATIO..MAXIMUM_CANDIDATE_AREA_RATIO) {
            return null
        }
        if (touchesFrameBounds(corners, normalized.size())) return null
        val sideLengths = corners.indices.map { index ->
            distance(corners[index], corners[(index + 1) % corners.size])
        }
        if (sideLengths.min() < min(normalized.cols(), normalized.rows()) * MINIMUM_SIDE_RATIO) {
            return null
        }

        val center = polygonCenter(corners)
        val border = borderEvidence(
            corners,
            center,
            normalized,
            gradient,
            supportedEdges,
        )
        val coreCorners = scaleCorners(corners, center, CORE_POLYGON_SCALE, normalized.size())
        val innerMask = polygonMask(coreCorners, normalized.size())
        val outerMask = outerRingMask(corners, center, normalized.size())
        val textInside = maskedDensity(textMask, innerMask)
        val textOutside = maskedDensity(textMask, outerMask)
        val paperCoverage = maskedDensity(paperMask, innerMask)
        val paperUniformity = luminanceUniformity(normalized, innerMask)
        val paperConfidence = Core.mean(paperLikelihood, innerMask).`val`[0] / 255.0
        val illuminationMean = MatOfDouble()
        val illuminationDeviation = MatOfDouble()
        val shadowDetected = try {
            Core.meanStdDev(illumination, illuminationMean, illuminationDeviation, innerMask)
            (illuminationDeviation.toArray().firstOrNull() ?: 0.0) > 24.0
        } finally {
            illuminationDeviation.release()
            illuminationMean.release()
        }
        val marginQuietness = (
            1.0 - (textOutside / max(textInside, MINIMUM_DENSITY_DENOMINATOR))
            ).coerceIn(0.0, 1.0)
        innerMask.release()
        outerMask.release()

        val aspectScore = aspectRatioScore(corners)
        val cornerScore = cornerAngleScore(corners)
        val rectangularity = rectangularityScore(corners)
        val fourCornerConfidence = (
            (cornerScore * FOUR_CORNER_ANGLE_WEIGHT) +
                (border.minimumCornerSupport * FOUR_CORNER_EDGE_WEIGHT)
            ).coerceIn(0.0, 1.0)
        val paperProbability = (
            (paperCoverage * PAPER_COVERAGE_WEIGHT) +
                (paperUniformity * PAPER_UNIFORMITY_WEIGHT) +
                (border.paperPolarity * PAPER_BOUNDARY_WEIGHT)
            ).coerceIn(0.0, 1.0)
        val contourCompleteness = (
            (border.averageCoverage * 0.45) +
                (border.minimumCoverage * 0.35) +
                (border.cornerSupport * 0.20)
            ).coerceIn(0.0, 1.0)
        val borderContinuity = border.averageContinuity
        val edgeStrength = (
            (border.averageStrength * 0.58) +
                (border.paperPolarity * 0.42)
            ).coerceIn(0.0, 1.0)

        val temporalStability = temporalStability(corners, normalized.size())
        val cornerMeasurements = corners.map { point ->
            (localMaximum(cornerResponse, point.x, point.y, CORNER_SUPPORT_RADIUS) /
                CORNER_EIGENVALUE_REFERENCE).coerceIn(0.0, 1.0)
        }
        val cornerConfidence = sqrt(cornerMeasurements.min() * cornerMeasurements.average())
        val geometryConfidence = (rectangularity * 0.65 + cornerScore * 0.20 +
            proposal.convexity * 0.15).coerceIn(0.0, 1.0)
        val perspectiveConfidence = perspectiveConfidence(corners, normalized.size())
        val edgeConfidence = sqrt(border.minimumCoverage * border.averageContinuity)
        val failureReasons = buildList {
            if (border.topCoverage < 0.45) add("Weak top edge")
            if (border.averageStrength < 0.10) add("Low contrast")
            if (textInside < 0.0012) add("Blank page region")
            if (shadowDetected) add("Shadow detected")
            if (cornerConfidence < 0.45) add("Low corner confidence")
            if (perspectiveConfidence < 0.40) add("Unstable perspective")
        }
        val areaScore = sqrt(areaRatio).coerceIn(0.0, 1.0)
        val score = (
            (areaScore * AREA_SCORE_WEIGHT) +
                (rectangularity * RECTANGULARITY_SCORE_WEIGHT) +
                (proposal.convexity * CONVEXITY_SCORE_WEIGHT) +
                (aspectScore * ASPECT_SCORE_WEIGHT) +
                (fourCornerConfidence * FOUR_CORNER_SCORE_WEIGHT)
            ).coerceIn(0.0, 1.0)

        val rejectionReason = when {
            rectangularity < MINIMUM_RECTANGULARITY -> "poor_rectangularity"
            cornerScore < MINIMUM_CORNER_ANGLE_SCORE -> "poor_corner_geometry"
            aspectScore <= 0.0 -> "impossible_aspect_ratio"
            proposal.convexity < MINIMUM_CONVEXITY -> "poor_convexity"
            border.minimumCoverage < MINIMUM_SIDE_EDGE_COVERAGE ->
                "incomplete_page_border"
            borderContinuity < MINIMUM_BORDER_CONTINUITY ->
                "discontinuous_page_border"
            edgeStrength < MINIMUM_EDGE_STRENGTH -> "weak_page_boundary"
            paperProbability < MINIMUM_PAPER_PROBABILITY -> "low_paper_probability"
            score < AUTOMATIC_ACCEPTANCE_CONFIDENCE -> "below_acceptance_confidence"
            else -> null
        }
        return ProductionGeometryCandidate(
            corners = corners,
            score = score,
            edgeStrength = edgeStrength,
            textDensity = textInside,
            contourCompleteness = contourCompleteness,
            aspectRatioScore = aspectScore,
            cornerAngleScore = cornerScore,
            fourCornerConfidence = fourCornerConfidence,
            rectangularity = rectangularity,
            convexity = proposal.convexity,
            borderContinuity = borderContinuity,
            paperProbability = paperProbability,
            marginQuietness = marginQuietness,
            temporalStability = temporalStability,
            areaRatio = areaRatio,
            accepted = rejectionReason == null,
            rejectionReason = rejectionReason,
            confidences = GeometryConfidences(
                paper = paperConfidence,
                geometry = geometryConfidence,
                corner = cornerConfidence,
                perspective = perspectiveConfidence,
                edge = edgeConfidence,
                failureReasons = failureReasons,
            ),
        )
    }

    private fun perspectiveConfidence(corners: List<Point>, size: Size): Double {
        // Unit coordinates make this independent of resolution and translation in pixels.
        val source = MatOfPoint2f(*corners.map { point ->
            Point(point.x / max(1.0, size.width - 1.0), point.y / max(1.0, size.height - 1.0))
        }.toTypedArray())
        val destination = MatOfPoint2f(Point(0.0, 0.0), Point(1.0, 0.0), Point(1.0, 1.0), Point(0.0, 1.0))
        val inverse = Mat()
        var transform: Mat? = null
        return try {
            val homography = Imgproc.getPerspectiveTransform(source, destination)
            transform = homography
            if (!Core.checkRange(homography) || abs(Core.determinant(homography)) < 1e-10) {
                return 0.0
            }
            if (Core.invert(homography, inverse, Core.DECOMP_SVD) == 0.0 || !Core.checkRange(inverse)) {
                return 0.0
            }
            val h = DoubleArray(9).also { homography.get(0, 0, it) }
            val denominators = source.toArray().map { point -> h[6] * point.x + h[7] * point.y + h[8] }
            if (denominators.any { abs(it) < 1e-8 } || denominators.min() * denominators.max() <= 0.0) {
                return 0.0 // A projective pole must not cross the page.
            }
            val condition = Core.norm(homography, Core.NORM_INF) * Core.norm(inverse, Core.NORM_INF)
            if (!condition.isFinite()) 0.0 else
                (1.0 - log10(max(1.0, condition)) / 4.0).coerceIn(0.0, 1.0)
        } catch (_: org.opencv.core.CvException) {
            0.0
        } finally {
            transform?.release()
            inverse.release()
            destination.release()
            source.release()
        }
    }

    private fun temporalStability(corners: List<Point>, imageSize: Size): Double {
        val previous = previousAcceptedCorners ?: return TEMPORAL_NEUTRAL_SCORE
        if (previous.size != DOCUMENT_CORNER_COUNT) return TEMPORAL_NEUTRAL_SCORE
        val width = max(1.0, imageSize.width - 1.0)
        val height = max(1.0, imageSize.height - 1.0)
        val normalized = corners.map { point -> Point(point.x / width, point.y / height) }
        val meanDistance = normalized.indices.map { index ->
            distance(normalized[index], previous[index])
        }.average()
        return (1.0 - (meanDistance / TEMPORAL_LOCK_DISTANCE)).coerceIn(0.0, 1.0)
    }

    private fun borderEvidence(
        corners: List<Point>,
        center: Point,
        normalized: Mat,
        gradient: Mat,
        supportedEdges: Mat,
    ): BorderMetrics {
        val sides = corners.indices.map { index ->
            sideEvidence(
                start = corners[index],
                end = corners[(index + 1) % corners.size],
                center = center,
                normalized = normalized,
                gradient = gradient,
                supportedEdges = supportedEdges,
            )
        }
        val cornerSupport = corners.map { point ->
            localMaximum(supportedEdges, point.x, point.y, CORNER_SUPPORT_RADIUS) / 255.0
        }
        return BorderMetrics(
            topCoverage = sides[corners.indices.minBy { index ->
                corners[index].y + corners[(index + 1) % corners.size].y
            }].coverage,
            averageStrength = sides.map(SideEvidence::strength).average(),
            averageCoverage = sides.map(SideEvidence::coverage).average(),
            minimumCoverage = sides.minOf(SideEvidence::coverage),
            averageContinuity = sides.map(SideEvidence::continuity).average(),
            paperPolarity = sides.map(SideEvidence::paperPolarity).average(),
            cornerSupport = cornerSupport.average(),
            minimumCornerSupport = cornerSupport.minOrNull() ?: 0.0,
        )
    }

    private fun rectangularityScore(corners: List<Point>): Double {
        val points = MatOfPoint2f(*corners.toTypedArray())
        return try {
            val rectangle = Imgproc.minAreaRect(points)
            val rectangleArea = rectangle.size.width * rectangle.size.height
            if (rectangleArea <= 0.0) {
                0.0
            } else {
                (polygonArea(corners) / rectangleArea).coerceIn(0.0, 1.0)
            }
        } finally {
            points.release()
        }
    }

    private fun sideEvidence(
        start: Point,
        end: Point,
        center: Point,
        normalized: Mat,
        gradient: Mat,
        supportedEdges: Mat,
    ): SideEvidence {
        val length = distance(start, end).coerceAtLeast(1.0)
        val samples = (length / BORDER_SAMPLE_SPACING).toInt()
            .coerceIn(MINIMUM_BORDER_SAMPLES, MAXIMUM_BORDER_SAMPLES)
        val midpoint = Point((start.x + end.x) / 2.0, (start.y + end.y) / 2.0)
        var normalX = -(end.y - start.y) / length
        var normalY = (end.x - start.x) / length
        if (
            (normalX * (midpoint.x - center.x)) +
            (normalY * (midpoint.y - center.y)) < 0.0
        ) {
            normalX = -normalX
            normalY = -normalY
        }
        var totalStrength = 0.0
        var supported = 0
        var currentRun = 0
        var longestRun = 0
        var polarity = 0.0
        var polaritySamples = 0
        for (sample in 0 until samples) {
            val progress = BORDER_SAMPLE_MARGIN +
                ((1.0 - (BORDER_SAMPLE_MARGIN * 2.0)) *
                    sample / max(1, samples - 1).toDouble())
            val x = start.x + ((end.x - start.x) * progress)
            val y = start.y + ((end.y - start.y) * progress)
            val strength = localMaximum(gradient, x, y, BORDER_SUPPORT_RADIUS) / 255.0
            val hasSupport = localMaximum(
                supportedEdges,
                x,
                y,
                BORDER_SUPPORT_RADIUS,
            ) > 0.0
            totalStrength += strength
            if (hasSupport) {
                supported += 1
                currentRun += 1
                longestRun = max(longestRun, currentRun)
            } else {
                currentRun = 0
            }
            val inside = sampleValue(
                normalized,
                x - (normalX * POLARITY_SAMPLE_DISTANCE),
                y - (normalY * POLARITY_SAMPLE_DISTANCE),
            )
            val outside = sampleValue(
                normalized,
                x + (normalX * POLARITY_SAMPLE_DISTANCE),
                y + (normalY * POLARITY_SAMPLE_DISTANCE),
            )
            if (inside != null && outside != null) {
                polarity += abs(inside - outside) / 255.0
                polaritySamples += 1
            }
        }
        return SideEvidence(
            strength = totalStrength / samples,
            coverage = supported.toDouble() / samples,
            continuity = longestRun.toDouble() / samples,
            paperPolarity = if (polaritySamples == 0) 0.0 else {
                (polarity / polaritySamples * POLARITY_GAIN).coerceIn(0.0, 1.0)
            },
        )
    }

    private fun refineCandidate(
        corners: List<Point>,
        gray: Mat,
        gradient: Mat,
        supportedEdges: Mat,
    ): List<Point> {
        val center = polygonCenter(corners)
        val searchRadius = (min(gray.cols(), gray.rows()) * EDGE_REFINEMENT_SEARCH_RATIO)
            .toInt().coerceIn(MINIMUM_EDGE_REFINEMENT_SEARCH, MAXIMUM_EDGE_REFINEMENT_SEARCH)
        val refinedLines = corners.indices.map { index ->
            refineLine(
                start = corners[index],
                end = corners[(index + 1) % corners.size],
                center = center,
                gray = gray,
                gradient = gradient,
                supportedEdges = supportedEdges,
                searchRadius = searchRadius,
            )
        }
        val intersections = corners.indices.map { index ->
            lineIntersection(
                refinedLines[Math.floorMod(index - 1, refinedLines.size)],
                refinedLines[index],
            ) ?: corners[index]
        }.mapIndexed { index, point ->
            if (
                !point.x.isFinite() ||
                !point.y.isFinite() ||
                distance(point, corners[index]) >
                searchRadius * MAXIMUM_CORNER_MOVEMENT_FACTOR
            ) {
                corners[index]
            } else {
                Point(
                    point.x.coerceIn(0.0, gray.cols() - 1.0),
                    point.y.coerceIn(0.0, gray.rows() - 1.0),
                )
            }
        }
        val subPixel = refineSubPixel(gray, intersections)
        return if (isConvex(subPixel) && polygonArea(subPixel) > 0.0) {
            subPixel
        } else {
            corners
        }
    }

    private fun refineLine(
        start: Point,
        end: Point,
        center: Point,
        gray: Mat,
        gradient: Mat,
        supportedEdges: Mat,
        searchRadius: Int,
    ): PositionedGeometryLine {
        val length = distance(start, end).coerceAtLeast(1.0)
        val midpoint = Point((start.x + end.x) / 2.0, (start.y + end.y) / 2.0)
        var normalX = -(end.y - start.y) / length
        var normalY = (end.x - start.x) / length
        if (
            (normalX * (midpoint.x - center.x)) +
            (normalY * (midpoint.y - center.y)) < 0.0
        ) {
            normalX = -normalX
            normalY = -normalY
        }
        val offsets = (-searchRadius..searchRadius)
        val scores = offsets.map { offset ->
            val shiftedStart = Point(
                start.x + (normalX * offset),
                start.y + (normalY * offset),
            )
            val shiftedEnd = Point(
                end.x + (normalX * offset),
                end.y + (normalY * offset),
            )
            val evidence = sideEvidence(
                shiftedStart,
                shiftedEnd,
                center,
                gray,
                gradient,
                supportedEdges,
            )
            (evidence.strength * 0.35) +
                (evidence.coverage * 0.25) +
                (evidence.continuity * 0.25) +
                (evidence.paperPolarity * 0.15) -
                ((abs(offset).toDouble() / searchRadius) * REFINEMENT_DISTANCE_PENALTY)
        }
        val bestIndex = scores.indices.maxBy { index -> scores[index] }
        val originalIndex = searchRadius
        val bestScore = scores[bestIndex]
        val originalScore = scores[originalIndex]
        val hasReliableImprovement = bestScore >= MINIMUM_REFINEMENT_EVIDENCE &&
            (
                bestIndex == originalIndex ||
                    bestScore >= originalScore + MINIMUM_REFINEMENT_GAIN
                )
        val bestOffset = if (hasReliableImprovement) {
            offsets.elementAt(bestIndex).toDouble()
        } else {
            0.0
        }
        val shiftedStart = Point(
            start.x + (normalX * bestOffset),
            start.y + (normalY * bestOffset),
        )
        val shiftedEnd = Point(
            end.x + (normalX * bestOffset),
            end.y + (normalY * bestOffset),
        )
        return PositionedGeometryLine.fromPoints(shiftedStart, shiftedEnd, center)
    }

    private fun refineSubPixel(gray: Mat, corners: List<Point>): List<Point> {
        if (corners.any { point ->
                point.x < SUBPIXEL_MARGIN ||
                    point.y < SUBPIXEL_MARGIN ||
                    point.x >= gray.cols() - SUBPIXEL_MARGIN ||
                    point.y >= gray.rows() - SUBPIXEL_MARGIN
            }
        ) {
            return corners
        }
        val points = MatOfPoint2f(*corners.toTypedArray())
        return try {
            Imgproc.cornerSubPix(
                gray,
                points,
                Size(SUBPIXEL_WINDOW, SUBPIXEL_WINDOW),
                Size(-1.0, -1.0),
                TermCriteria(
                    TermCriteria.EPS + TermCriteria.COUNT,
                    SUBPIXEL_ITERATIONS,
                    SUBPIXEL_EPSILON,
                ),
            )
            points.toArray().mapIndexed { index, point ->
                point.takeIf {
                    distance(it, corners[index]) <= MAXIMUM_SUBPIXEL_MOVEMENT
                } ?: corners[index]
            }
        } finally {
            points.release()
        }
    }

    private fun deduplicateCandidates(
        candidates: List<GeometryProposal>,
        imageSize: Size,
    ): List<GeometryProposal> {
        val accepted = mutableListOf<GeometryProposal>()
        val imageArea = imageSize.width * imageSize.height
        for (source in CandidateSource.entries.filter { it != CandidateSource.REFINED }) {
            var acceptedForSource = 0
            val sourceCandidates = candidates.filter { it.source == source }
                .sortedByDescending { candidate -> polygonArea(candidate.corners) }
            for (candidate in sourceCandidates) {
                val ordered = orderedCorners(candidate.corners) ?: continue
                if (ordered.any { point ->
                        point.x !in 0.0..(imageSize.width - 1.0) ||
                            point.y !in 0.0..(imageSize.height - 1.0)
                    }
                ) {
                    continue
                }
                if (touchesFrameBounds(ordered, imageSize)) continue
                val areaRatio = polygonArea(ordered) / max(1.0, imageArea)
                if (areaRatio !in
                    MINIMUM_CANDIDATE_AREA_RATIO..MAXIMUM_CANDIDATE_AREA_RATIO
                ) {
                    continue
                }
                val normalized = candidate.copy(corners = ordered)
                if (accepted.none { existing ->
                        normalizedCornerDistance(existing.corners, ordered) <
                            CANDIDATE_DUPLICATE_DISTANCE
                    }
                ) {
                    accepted.add(normalized)
                    acceptedForSource += 1
                    if (acceptedForSource >= MAXIMUM_CANDIDATES_PER_SOURCE) break
                }
            }
        }
        return accepted.take(MAXIMUM_GEOMETRY_CANDIDATES)
    }

    private fun touchesFrameBounds(corners: List<Point>, imageSize: Size): Boolean {
        val margin = max(
            MINIMUM_FRAME_EXCLUSION_PIXELS.toDouble(),
            min(imageSize.width, imageSize.height) * FRAME_EXCLUSION_RATIO,
        )
        return corners.any { point ->
            point.x <= margin ||
                point.y <= margin ||
                point.x >= imageSize.width - 1.0 - margin ||
                point.y >= imageSize.height - 1.0 - margin
        }
    }

    private fun normalizedCornerDistance(
        first: List<Point>,
        second: List<Point>,
    ): Double {
        val diagonal = hypot(
            max(first.maxOf { point -> point.x }, second.maxOf { point -> point.x }),
            max(first.maxOf { point -> point.y }, second.maxOf { point -> point.y }),
        ).coerceAtLeast(1.0)
        return first.indices.map { index -> distance(first[index], second[index]) }
            .average() / diagonal
    }

    private fun orderedCorners(points: List<Point>): List<Point>? {
        if (points.size != DOCUMENT_CORNER_COUNT) return null
        if (points.toSet().size != DOCUMENT_CORNER_COUNT) return null
        val center = polygonCenter(points)
        val angular = points.sortedBy { point ->
            atan2(point.y - center.y, point.x - center.x)
        }
        val topLeftIndex = angular.indices.minBy { index ->
            angular[index].x + angular[index].y
        }
        var ordered = List(DOCUMENT_CORNER_COUNT) { offset ->
            angular[(topLeftIndex + offset) % DOCUMENT_CORNER_COUNT]
        }
        val firstCross = (
            (ordered[1].x - ordered[0].x) * (ordered[2].y - ordered[1].y)
            ) - (
            (ordered[1].y - ordered[0].y) * (ordered[2].x - ordered[1].x)
            )
        if (firstCross < 0.0) {
            ordered = listOf(ordered[0], ordered[3], ordered[2], ordered[1])
        }
        return ordered.takeIf(::isConvex)
    }

    private fun polygonMask(corners: List<Point>, size: Size): Mat {
        val mask = Mat.zeros(size, CvType.CV_8UC1)
        val polygon = MatOfPoint(*corners.toTypedArray())
        try {
            Imgproc.fillConvexPoly(mask, polygon, Scalar.all(255.0), Imgproc.LINE_8)
        } finally {
            polygon.release()
        }
        return mask
    }

    private fun outerRingMask(corners: List<Point>, center: Point, size: Size): Mat {
        val outer = polygonMask(
            scaleCorners(corners, center, OUTER_POLYGON_SCALE, size),
            size,
        )
        val inner = polygonMask(corners, size)
        return try {
            Core.subtract(outer, inner, outer)
            outer.clone()
        } finally {
            inner.release()
            outer.release()
        }
    }

    private fun scaleCorners(
        corners: List<Point>,
        center: Point,
        scale: Double,
        size: Size,
    ): List<Point> = corners.map { point ->
        Point(
            (center.x + ((point.x - center.x) * scale))
                .coerceIn(0.0, size.width - 1.0),
            (center.y + ((point.y - center.y) * scale))
                .coerceIn(0.0, size.height - 1.0),
        )
    }

    private fun maskedDensity(source: Mat, mask: Mat): Double {
        val maskPixels = Core.countNonZero(mask)
        if (maskPixels <= 0) return 0.0
        val selected = Mat()
        return try {
            Core.bitwise_and(source, mask, selected)
            Core.countNonZero(selected).toDouble() / maskPixels
        } finally {
            selected.release()
        }
    }

    private fun luminanceUniformity(source: Mat, mask: Mat): Double {
        if (Core.countNonZero(mask) <= 0) return 0.0
        val sourceFloat = Mat()
        val squared = Mat()
        return try {
            source.convertTo(sourceFloat, CvType.CV_32FC1)
            Core.multiply(sourceFloat, sourceFloat, squared)
            val mean = Core.mean(sourceFloat, mask).`val`[0]
            val meanSquared = Core.mean(squared, mask).`val`[0]
            val deviation = sqrt(max(0.0, meanSquared - (mean * mean)))
            (1.0 - (deviation / MAXIMUM_DOCUMENT_LUMINANCE_DEVIATION))
                .coerceIn(0.0, 1.0)
        } finally {
            squared.release()
            sourceFloat.release()
        }
    }

    private fun aspectRatioScore(corners: List<Point>): Double {
        val width = (distance(corners[0], corners[1]) +
            distance(corners[3], corners[2])) / 2.0
        val height = (distance(corners[0], corners[3]) +
            distance(corners[1], corners[2])) / 2.0
        val ratio = max(width, height) / max(1.0, min(width, height))
        if (ratio > MAXIMUM_DOCUMENT_ASPECT_RATIO) return 0.0
        val canonical = CANONICAL_ASPECT_RATIOS.maxOf { target ->
            (1.0 - (abs(ratio - target) / target)).coerceIn(0.0, 1.0)
        }
        val flexible = when {
            ratio <= 1.0 -> 0.0
            ratio <= 2.0 -> 1.0
            ratio <= 6.0 -> 1.0 - ((ratio - 2.0) / 8.0)
            else -> 0.45
        }
        return max(canonical, flexible).coerceIn(0.0, 1.0)
    }

    private fun cornerAngleScore(corners: List<Point>): Double {
        val scores = corners.indices.map { index ->
            val previous = corners[Math.floorMod(index - 1, corners.size)]
            val current = corners[index]
            val next = corners[(index + 1) % corners.size]
            val firstX = previous.x - current.x
            val firstY = previous.y - current.y
            val secondX = next.x - current.x
            val secondY = next.y - current.y
            val denominator = hypot(firstX, firstY) * hypot(secondX, secondY)
            if (denominator <= 0.0) {
                0.0
            } else {
                (1.0 - (abs((firstX * secondX) + (firstY * secondY)) /
                    denominator)).coerceIn(0.0, 1.0)
            }
        }
        return scores.average()
    }

    private fun textDensityScore(density: Double): Double = when {
        density <= 0.0 -> 0.0
        density < MINIMUM_USEFUL_TEXT_DENSITY ->
            density / MINIMUM_USEFUL_TEXT_DENSITY * 0.45
        density <= IDEAL_TEXT_DENSITY -> 0.45 +
            ((density - MINIMUM_USEFUL_TEXT_DENSITY) /
                (IDEAL_TEXT_DENSITY - MINIMUM_USEFUL_TEXT_DENSITY) * 0.55)
        density <= MAXIMUM_DOCUMENT_TEXT_DENSITY -> 1.0
        density >= MAXIMUM_TEXTURE_DENSITY -> 0.0
        else -> 1.0 - ((density - MAXIMUM_DOCUMENT_TEXT_DENSITY) /
            (MAXIMUM_TEXTURE_DENSITY - MAXIMUM_DOCUMENT_TEXT_DENSITY))
    }.coerceIn(0.0, 1.0)

    private fun isConvex(corners: List<Point>): Boolean {
        if (corners.size != DOCUMENT_CORNER_COUNT) return false
        var sign = 0
        for (index in corners.indices) {
            val first = corners[index]
            val second = corners[(index + 1) % corners.size]
            val third = corners[(index + 2) % corners.size]
            val cross = ((second.x - first.x) * (third.y - second.y)) -
                ((second.y - first.y) * (third.x - second.x))
            if (abs(cross) <= MINIMUM_CONVEX_CROSS_PRODUCT) return false
            val currentSign = if (cross > 0.0) 1 else -1
            if (sign == 0) sign = currentSign else if (sign != currentSign) return false
        }
        return true
    }

    private fun polygonArea(corners: List<Point>): Double {
        var twiceArea = 0.0
        for (index in corners.indices) {
            val current = corners[index]
            val next = corners[(index + 1) % corners.size]
            twiceArea += (current.x * next.y) - (next.x * current.y)
        }
        return abs(twiceArea) / 2.0
    }

    private fun polygonCenter(corners: List<Point>): Point = Point(
        corners.sumOf { point -> point.x } / corners.size,
        corners.sumOf { point -> point.y } / corners.size,
    )

    private fun localMaximum(source: Mat, x: Double, y: Double, radius: Int): Double {
        val centerX = x.toInt()
        val centerY = y.toInt()
        var maximum = 0.0
        for (row in centerY - radius..centerY + radius) {
            if (row !in 0 until source.rows()) continue
            for (column in centerX - radius..centerX + radius) {
                if (column !in 0 until source.cols()) continue
                maximum = max(maximum, source.get(row, column)?.firstOrNull() ?: 0.0)
            }
        }
        return maximum
    }

    private fun sampleValue(source: Mat, x: Double, y: Double): Double? {
        val column = x.toInt()
        val row = y.toInt()
        if (column !in 0 until source.cols() || row !in 0 until source.rows()) return null
        return source.get(row, column)?.firstOrNull()
    }

    private fun lineIntersection(
        first: PositionedGeometryLine,
        second: PositionedGeometryLine,
    ): Point? {
        val determinant = (first.a * second.b) - (second.a * first.b)
        if (abs(determinant) <= MINIMUM_LINE_DETERMINANT) return null
        return Point(
            ((first.b * second.c) - (second.b * first.c)) / determinant,
            ((second.a * first.c) - (first.a * second.c)) / determinant,
        )
    }

    private fun normalizeOrientation(angle: Double): Double {
        var output = angle % Math.PI
        if (output < 0.0) output += Math.PI
        return output
    }

    private fun orientationDistance(first: Double, second: Double): Double {
        val difference = abs(first - second)
        return min(difference, Math.PI - difference)
    }

    private fun otsuLevel(source: Mat): Double {
        val binary = Mat()
        return try {
            Imgproc.threshold(
                source,
                binary,
                0.0,
                255.0,
                Imgproc.THRESH_BINARY + Imgproc.THRESH_OTSU,
            )
        } finally {
            binary.release()
        }
    }

    private fun stat(stats: Mat, row: Int, column: Int): Int {
        return stats.get(row, column)?.firstOrNull()?.toInt() ?: 0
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

    private fun distance(first: Point, second: Point): Double =
        hypot(first.x - second.x, first.y - second.y)

    private data class GeometryProposal(
        val corners: List<Point>,
        val convexity: Double,
        val source: CandidateSource,
    )

    private enum class CandidateSource {
        EDGE_CONTOUR,
        PAPER_BOUNDARY,
        PAPER_CONTOUR,
        ADAPTIVE_PAPER,
        CONNECTED_COMPONENT,
        HOUGH_LINES,
        REFINED,
    }

    private data class GeometryLine(
        val a: Double,
        val b: Double,
        val c: Double,
        val angle: Double,
        val length: Double,
    ) {
        companion object {
            fun from(start: Point, end: Point): GeometryLine {
                val length = hypot(end.x - start.x, end.y - start.y).coerceAtLeast(1.0)
                val a = -(end.y - start.y) / length
                val b = (end.x - start.x) / length
                val c = -((a * start.x) + (b * start.y))
                return GeometryLine(
                    a = a,
                    b = b,
                    c = c,
                    angle = normalizeLineAngle(atan2(end.y - start.y, end.x - start.x)),
                    length = length,
                )
            }

            private fun normalizeLineAngle(angle: Double): Double {
                var output = angle % Math.PI
                if (output < 0.0) output += Math.PI
                return output
            }
        }
    }

    private data class PositionedGeometryLine(
        val a: Double,
        val b: Double,
        val c: Double,
        val length: Double,
        val position: Double,
    ) {
        companion object {
            fun fromPoints(
                start: Point,
                end: Point,
                center: Point,
            ): PositionedGeometryLine {
                val line = GeometryLine.from(start, end)
                return PositionedGeometryLine(
                    a = line.a,
                    b = line.b,
                    c = line.c,
                    length = line.length,
                    position = (line.a * center.x) + (line.b * center.y) + line.c,
                )
            }
        }
    }

    private data class SideEvidence(
        val strength: Double,
        val coverage: Double,
        val continuity: Double,
        val paperPolarity: Double,
    )

    private data class BorderMetrics(
        val topCoverage: Double,
        val averageStrength: Double,
        val averageCoverage: Double,
        val minimumCoverage: Double,
        val averageContinuity: Double,
        val paperPolarity: Double,
        val cornerSupport: Double,
        val minimumCornerSupport: Double,
    )

    private companion object {
        const val PAPER_SEED_LIKELIHOOD = 0.72
        const val PAPER_GROWTH_LIKELIHOOD = 0.46
        const val CORNER_EIGENVALUE_REFERENCE = 0.02
        const val MAXIMUM_ANALYSIS_DIMENSION = 960
        const val DENOISE_KERNEL = 3
        const val ILLUMINATION_KERNEL_DIVISOR = 20
        const val MINIMUM_ILLUMINATION_KERNEL = 31
        const val MAXIMUM_ILLUMINATION_KERNEL = 101
        const val ILLUMINATION_BLUR_SIGMA = 24.0
        const val NORMALIZED_PAPER_VALUE = 236.0
        const val ADAPTIVE_NORMALIZATION_CLIP = 1.8
        const val ADAPTIVE_NORMALIZATION_GRID = 8.0
        const val MINIMUM_DATA_DRIVEN_EDGE_LEVEL = 24.0
        const val CANNY_LOW_FRACTION = 0.42
        const val EDGE_CLOSE_KERNEL = 5.0
        const val EDGE_CLOSE_ITERATIONS = 2
        const val EDGE_SUPPORT_KERNEL = 3.0
        const val TEXT_WINDOW_DIVISOR = 44
        const val MINIMUM_TEXT_WINDOW = 31
        const val MAXIMUM_TEXT_WINDOW = 81
        const val TEXT_ADAPTIVE_BIAS = 11.0
        const val TEXT_CLOSE_KERNEL = 3.0
        const val PAPER_TEXTURE_SIGMA = 3.0
        const val PAPER_TEXTURE_DENSITY_WINDOW = 21.0
        const val PAPER_RECONSTRUCTION_KERNEL_RATIO = 0.018
        const val MINIMUM_PAPER_RECONSTRUCTION_KERNEL = 11
        const val MAXIMUM_PAPER_RECONSTRUCTION_KERNEL = 31
        const val PAPER_CLOSE_ITERATIONS = 2
        const val ADAPTIVE_PAPER_WINDOW_DIVISOR = 7
        const val MINIMUM_ADAPTIVE_PAPER_WINDOW = 51
        const val MAXIMUM_ADAPTIVE_PAPER_WINDOW = 151
        const val ADAPTIVE_PAPER_BIAS = -2.0
        const val ADAPTIVE_PAPER_CLOSE_KERNEL = 15.0
        const val ADAPTIVE_PAPER_CLOSE_ITERATIONS = 2
        const val MINIMUM_COMPONENT_PIXEL_RATIO = 0.0015
        const val MINIMUM_COMPONENT_DIMENSION = 48
        const val MINIMUM_CANDIDATE_AREA_RATIO = 0.35
        const val MAXIMUM_CANDIDATE_AREA_RATIO = 0.975
        const val FRAME_EXCLUSION_RATIO = 0.006
        const val MINIMUM_FRAME_EXCLUSION_PIXELS = 3
        const val MINIMUM_SIDE_RATIO = 0.055
        const val DOCUMENT_CORNER_COUNT = 4
        const val MAXIMUM_CANDIDATES_PER_SOURCE = 3
        const val MAXIMUM_GEOMETRY_CANDIDATES = 5
        const val MAXIMUM_DIAGNOSTIC_CANDIDATES = 5
        const val CANDIDATE_DUPLICATE_DISTANCE = 0.018
        val CONTOUR_APPROXIMATION_RATIOS =
            doubleArrayOf(0.008, 0.012, 0.016, 0.022, 0.030, 0.042)
        const val HOUGH_ANGLE_RESOLUTION = 360.0
        const val HOUGH_VOTE_RATIO = 0.055
        const val HOUGH_MINIMUM_LINE_RATIO = 0.18
        const val HOUGH_MAXIMUM_GAP_RATIO = 0.035
        const val MINIMUM_HOUGH_SEGMENTS = 4
        const val HOUGH_ORIENTATION_BINS = 36
        const val HOUGH_FAMILY_TOLERANCE = Math.PI / 15.0
        const val HOUGH_LINE_DEDUPLICATION_SPACING = 0.018
        const val HOUGH_MINIMUM_PAIR_SEPARATION = 0.14
        const val MAXIMUM_LINES_PER_FAMILY = 7
        const val MAXIMUM_HOUGH_CANDIDATES = 180
        const val CORE_POLYGON_SCALE = 0.90
        const val OUTER_POLYGON_SCALE = 1.065
        const val PAPER_COVERAGE_WEIGHT = 0.40
        const val PAPER_UNIFORMITY_WEIGHT = 0.32
        const val PAPER_BOUNDARY_WEIGHT = 0.28
        const val MAXIMUM_DOCUMENT_LUMINANCE_DEVIATION = 72.0
        const val MINIMUM_PAPER_UNIFORMITY = 0.18
        const val MINIMUM_DENSITY_DENOMINATOR = 0.002
        const val BORDER_SAMPLE_SPACING = 7.0
        const val MINIMUM_BORDER_SAMPLES = 28
        const val MAXIMUM_BORDER_SAMPLES = 180
        const val BORDER_SAMPLE_MARGIN = 0.035
        const val BORDER_SUPPORT_RADIUS = 2
        const val CORNER_SUPPORT_RADIUS = 4
        const val POLARITY_SAMPLE_DISTANCE = 4.0
        const val POLARITY_GAIN = 4.0
        const val AREA_SCORE_WEIGHT = 0.24
        const val RECTANGULARITY_SCORE_WEIGHT = 0.23
        const val CONVEXITY_SCORE_WEIGHT = 0.16
        const val ASPECT_SCORE_WEIGHT = 0.13
        const val FOUR_CORNER_SCORE_WEIGHT = 0.24
        const val FOUR_CORNER_ANGLE_WEIGHT = 0.65
        const val FOUR_CORNER_EDGE_WEIGHT = 0.35
        const val MINIMUM_RECTANGULARITY = 0.72
        const val MINIMUM_CORNER_ANGLE_SCORE = 0.48
        const val MINIMUM_CONVEXITY = 0.70
        const val MINIMUM_SIDE_EDGE_COVERAGE = 0.20
        const val MINIMUM_BORDER_CONTINUITY = 0.18
        const val MINIMUM_EDGE_STRENGTH = 0.15
        const val MINIMUM_PAPER_PROBABILITY = 0.28
        const val MINIMUM_TEXT_SUBSTITUTE_SCORE = 0.64
        const val MINIMUM_INFORMATION_DENSITY = 0.0012
        const val MINIMUM_BLANK_PAGE_PROBABILITY = 0.62
        const val AUTOMATIC_ACCEPTANCE_CONFIDENCE = 0.62
        const val MINIMUM_USEFUL_TEXT_DENSITY = 0.003
        const val IDEAL_TEXT_DENSITY = 0.055
        const val MAXIMUM_DOCUMENT_TEXT_DENSITY = 0.24
        const val MAXIMUM_TEXTURE_DENSITY = 0.48
        const val MAXIMUM_DOCUMENT_ASPECT_RATIO = 10.0
        val CANONICAL_ASPECT_RATIOS = doubleArrayOf(1.294, 1.414, 1.586, 2.0, 3.0)
        const val EDGE_REFINEMENT_SEARCH_RATIO = 0.022
        const val MINIMUM_EDGE_REFINEMENT_SEARCH = 6
        const val MAXIMUM_EDGE_REFINEMENT_SEARCH = 24
        const val MAXIMUM_CORNER_MOVEMENT_FACTOR = 1.7
        const val REFINEMENT_DISTANCE_PENALTY = 0.12
        const val MINIMUM_REFINEMENT_EVIDENCE = 0.28
        const val MINIMUM_REFINEMENT_GAIN = 0.035
        const val SUBPIXEL_MARGIN = 7.0
        const val SUBPIXEL_WINDOW = 5.0
        const val SUBPIXEL_ITERATIONS = 24
        const val SUBPIXEL_EPSILON = 0.01
        const val MAXIMUM_SUBPIXEL_MOVEMENT = 3.0
        const val MINIMUM_CONVEX_CROSS_PRODUCT = 0.000001
        const val MINIMUM_LINE_DETERMINANT = 0.000001
        const val TEMPORAL_NEUTRAL_SCORE = 0.45
        const val TEMPORAL_LOCK_DISTANCE = 0.055
        const val DEBUG_CANDIDATE_STROKE = 2
        const val DEBUG_WINNER_STROKE = 4
        const val DEBUG_CORNER_RADIUS = 6
    }
}
