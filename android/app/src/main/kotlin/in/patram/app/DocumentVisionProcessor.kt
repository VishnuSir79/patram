package `in`.patram.app

import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import org.opencv.android.OpenCVLoader
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfInt
import org.opencv.core.MatOfPoint
import org.opencv.core.MatOfPoint2f
import org.opencv.core.Point
import org.opencv.core.Rect
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

internal class DocumentVisionProcessor {
    private val fileSequence = AtomicInteger()

    init {
        check(OpenCVLoader.initLocal()) { "OpenCV initialization failed." }
    }

    fun detectFrame(
        luminance: ByteArray,
        width: Int,
        height: Int,
        rowStride: Int,
        rotationDegrees: Int,
        mirrored: Boolean,
    ): Map<String, Any> {
        require(width > 0 && height > 0 && rowStride >= width)
        val padded = Mat(height, rowStride, CvType.CV_8UC1)
        padded.put(0, 0, luminance)
        val compact = padded.submat(Rect(0, 0, width, height)).clone()
        val oriented = rotate(compact, rotationDegrees)
        val matchingPreview = if (mirrored) {
            Mat().also { Core.flip(oriented, it, 1) }
        } else {
            oriented
        }
        return try {
            detectionMap(detectDocument(matchingPreview))
        } finally {
            if (matchingPreview !== oriented) matchingPreview.release()
            if (oriented !== compact) oriented.release()
            compact.release()
            padded.release()
        }
    }

    fun detectImage(path: String): Map<String, Any> {
        val image = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!image.empty())
        val gray = Mat()
        val encoded = MatOfByte()
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, PREVIEW_JPEG_QUALITY)
        var preview: Mat? = null
        return try {
            Imgproc.cvtColor(image, gray, Imgproc.COLOR_BGR2GRAY)
            val detection = detectDocument(gray)
            preview = boundedResize(image, PREVIEW_MAXIMUM_DIMENSION)
            check(Imgcodecs.imencode(".jpg", preview, encoded, parameters))
            HashMap<String, Any>(detectionMap(detection)).apply {
                put("width", image.cols())
                put("height", image.rows())
                put("preview", encoded.toArray())
            }
        } finally {
            parameters.release()
            encoded.release()
            if (preview !== image) preview?.release()
            gray.release()
            image.release()
        }
    }

    fun correctPerspective(
        path: String,
        corners: List<Double>,
        quarterTurns: Int,
    ): Map<String, Any> {
        require(corners.size == CORNER_VALUE_COUNT)
        val original = Imgcodecs.imread(path, Imgcodecs.IMREAD_COLOR)
        require(!original.empty())
        val oriented = rotate(original, Math.floorMod(quarterTurns, 4) * 90)
        val sourcePoints = MatOfPoint2f(
            Point(corners[0] * (oriented.cols() - 1), corners[1] * (oriented.rows() - 1)),
            Point(corners[2] * (oriented.cols() - 1), corners[3] * (oriented.rows() - 1)),
            Point(corners[4] * (oriented.cols() - 1), corners[5] * (oriented.rows() - 1)),
            Point(corners[6] * (oriented.cols() - 1), corners[7] * (oriented.rows() - 1)),
        )
        val source = sourcePoints.toArray()
        val width = max(
            distance(source[0], source[1]),
            distance(source[3], source[2]),
        ).toInt().coerceIn(MINIMUM_OUTPUT_DIMENSION, oriented.cols())
        val height = max(
            distance(source[0], source[3]),
            distance(source[1], source[2]),
        ).toInt().coerceIn(MINIMUM_OUTPUT_DIMENSION, oriented.rows())
        val destinationPoints = MatOfPoint2f(
            Point(0.0, 0.0),
            Point((width - 1).toDouble(), 0.0),
            Point((width - 1).toDouble(), (height - 1).toDouble()),
            Point(0.0, (height - 1).toDouble()),
        )
        val transform = Imgproc.getPerspectiveTransform(sourcePoints, destinationPoints)
        val flattened = Mat()
        val parameters = MatOfInt(Imgcodecs.IMWRITE_JPEG_QUALITY, OUTPUT_JPEG_QUALITY)
        return try {
            Imgproc.warpPerspective(
                oriented,
                flattened,
                transform,
                Size(width.toDouble(), height.toDouble()),
                Imgproc.INTER_CUBIC,
                Core.BORDER_REPLICATE,
            )
            val sourceFile = File(path)
            val parent = requireNotNull(sourceFile.parentFile)
            val output = File(
                parent,
                "patram-page-${System.currentTimeMillis()}-${fileSequence.incrementAndGet()}.jpg",
            )
            check(Imgcodecs.imwrite(output.path, flattened, parameters))
            mapOf(
                "path" to output.path,
                "width" to width,
                "height" to height,
            )
        } finally {
            parameters.release()
            flattened.release()
            transform.release()
            destinationPoints.release()
            sourcePoints.release()
            if (oriented !== original) oriented.release()
            original.release()
        }
    }

    fun renderPreview(path: String, maximumDimension: Int): ByteArray {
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

    private fun detectDocument(gray: Mat): DetectionCandidate? {
        val reduced = boundedResize(gray, ANALYSIS_MAXIMUM_DIMENSION)
        val blurred = Mat()
        val edges = Mat()
        val kernel = Imgproc.getStructuringElement(Imgproc.MORPH_RECT, Size(3.0, 3.0))
        val connected = Mat()
        val hierarchy = Mat()
        val contours = mutableListOf<MatOfPoint>()
        try {
            Imgproc.GaussianBlur(reduced, blurred, Size(5.0, 5.0), 0.0)
            Imgproc.Canny(blurred, edges, 60.0, 180.0, 3, true)
            Imgproc.morphologyEx(
                edges,
                connected,
                Imgproc.MORPH_CLOSE,
                kernel,
                Point(-1.0, -1.0),
                2,
            )
            Imgproc.findContours(
                connected,
                contours,
                hierarchy,
                Imgproc.RETR_LIST,
                Imgproc.CHAIN_APPROX_SIMPLE,
            )
            val imageArea = reduced.cols().toDouble() * reduced.rows().toDouble()
            val candidates = contours
                .map { contour -> contour to abs(Imgproc.contourArea(contour)) }
                .filter { (_, area) -> area / imageArea >= MINIMUM_DOCUMENT_AREA }
                .sortedByDescending { (_, area) -> area }
                .take(MAXIMUM_CONTOUR_CANDIDATES)

            var best: DetectionCandidate? = null
            for ((contour, area) in candidates) {
                val curve = MatOfPoint2f(*contour.toArray())
                val polygon = MatOfPoint2f()
                try {
                    val perimeter = Imgproc.arcLength(curve, true)
                    Imgproc.approxPolyDP(curve, polygon, perimeter * 0.02, true)
                    if (polygon.total() != DOCUMENT_CORNER_COUNT.toLong()) continue
                    val convexPolygon = MatOfPoint(*polygon.toArray())
                    val isConvex = try {
                        Imgproc.isContourConvex(convexPolygon)
                    } finally {
                        convexPolygon.release()
                    }
                    if (!isConvex) continue
                    val ordered = orderedCorners(polygon.toArray())
                    val normalized = ordered.map { point ->
                        Point(
                            point.x / max(1, reduced.cols() - 1),
                            point.y / max(1, reduced.rows() - 1),
                        )
                    }
                    val confidence = confidence(normalized, area / imageArea)
                    if (best == null || confidence > best.confidence) {
                        best = DetectionCandidate(normalized, confidence)
                    }
                } finally {
                    polygon.release()
                    curve.release()
                }
            }
            return best
        } finally {
            contours.forEach(Mat::release)
            hierarchy.release()
            connected.release()
            kernel.release()
            edges.release()
            blurred.release()
            if (reduced !== gray) reduced.release()
        }
    }

    private fun orderedCorners(points: Array<Point>): List<Point> {
        require(points.size == DOCUMENT_CORNER_COUNT)
        val topLeft = points.minBy { point -> point.x + point.y }
        val topRight = points.maxBy { point -> point.x - point.y }
        val bottomRight = points.maxBy { point -> point.x + point.y }
        val bottomLeft = points.minBy { point -> point.x - point.y }
        return listOf(topLeft, topRight, bottomRight, bottomLeft)
    }

    private fun confidence(corners: List<Point>, areaRatio: Double): Double {
        val areaScore = ((areaRatio - MINIMUM_DOCUMENT_AREA) / 0.7).coerceIn(0.0, 1.0)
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
        return ((areaScore * 0.65) + (rectangularity * 0.35)).coerceIn(0.0, 1.0)
    }

    private fun detectionMap(candidate: DetectionCandidate?): Map<String, Any> {
        if (candidate == null) {
            return mapOf("detected" to false, "confidence" to 0.0)
        }
        return mapOf(
            "detected" to true,
            "confidence" to candidate.confidence,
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
    )

    private companion object {
        const val ANALYSIS_MAXIMUM_DIMENSION = 720
        const val PREVIEW_MAXIMUM_DIMENSION = 1600
        const val THUMBNAIL_MAXIMUM_DIMENSION = 320
        const val MINIMUM_PREVIEW_DIMENSION = 64
        const val MINIMUM_DOCUMENT_AREA = 0.12
        const val MAXIMUM_CONTOUR_CANDIDATES = 16
        const val DOCUMENT_CORNER_COUNT = 4
        const val CORNER_VALUE_COUNT = 8
        const val MINIMUM_OUTPUT_DIMENSION = 96
        const val PREVIEW_JPEG_QUALITY = 88
        const val THUMBNAIL_JPEG_QUALITY = 82
        const val OUTPUT_JPEG_QUALITY = 92
    }
}
