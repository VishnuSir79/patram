package `in`.patram.app

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import java.io.File
import kotlin.math.abs
import kotlin.math.max
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfPoint
import org.opencv.core.MatOfPoint2f
import org.opencv.core.Point
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc

@RunWith(AndroidJUnit4::class)
class ScannerQualityComparisonTest {
    @Test
    fun generatesGeometryAndEnhancementComparison() {
        DocumentVisionProcessor.ensureOpenCv()
        val context = ApplicationProvider.getApplicationContext<Context>()
        val outputDirectory = requireNotNull(
            context.getExternalFilesDir("scanner-validation"),
        ).also { directory ->
            directory.listFiles()?.forEach(File::delete)
            assertTrue(directory.exists() || directory.mkdirs())
        }
        val source = syntheticCapture()
        val sourceFile = File(context.cacheDir, "scanner-quality-source.jpg")
        assertTrue(Imgcodecs.imwrite(sourceFile.path, source))
        source.release()

        val vision = DocumentVisionProcessor()
        val detection = vision.detectImage(sourceFile.path)
        assertEquals(true, detection["detected"])
        @Suppress("UNCHECKED_CAST")
        val corners = detection["corners"] as List<Double>
        assertDocumentGeometry(corners)
        val crop = vision.correctPerspective(sourceFile.path, corners, 0)
        val cropPath = crop["path"] as String
        val cropped = Imgcodecs.imread(cropPath, Imgcodecs.IMREAD_COLOR)
        assertTrue(!cropped.empty())
        val diagnostics = ScannerEnhancementEngineV3().diagnostics(
            cropped,
            MAGIC_COLOR_RECIPE,
            ULTRA_RECIPE,
        )
        try {
            assertTrue(
                Imgcodecs.imwrite(
                    File(outputDirectory, "illumination.jpg").path,
                    diagnostics.illumination,
                ),
            )
            assertTrue(
                Imgcodecs.imwrite(
                    File(outputDirectory, "white.jpg").path,
                    diagnostics.white,
                ),
            )
            assertTrue(
                Imgcodecs.imwrite(
                    File(outputDirectory, "ocr-input.png").path,
                    diagnostics.ocrInput,
                ),
            )
        } finally {
            diagnostics.release()
        }

        val enhancer = ImageEnhancementProcessor(context.cacheDir)
        try {
            val original = writeComparisonImage(
                enhancer,
                cropPath,
                EnhancementFilter.ORIGINAL,
                ORIGINAL_RECIPE,
                File(outputDirectory, "original.jpg"),
            )
            val magic = writeComparisonImage(
                enhancer,
                cropPath,
                EnhancementFilter.MAGIC_COLOR,
                MAGIC_COLOR_RECIPE,
                File(outputDirectory, "magic-color.jpg"),
            )
            val ultra = writeComparisonImage(
                enhancer,
                cropPath,
                EnhancementFilter.ULTRA,
                ULTRA_RECIPE,
                File(outputDirectory, "ultra.jpg"),
            )
            assertEnhancementSeparation(original, magic, ultra)
            writeContactSheet(original, magic, ultra, File(outputDirectory, "comparison.jpg"))
            original.release()
            magic.release()
            ultra.release()
        } finally {
            enhancer.close()
            cropped.release()
            File(cropPath).delete()
            sourceFile.delete()
        }
        println("PATRAM_SCANNER_COMPARISON=${outputDirectory.path}")
    }

    private fun writeComparisonImage(
        enhancer: ImageEnhancementProcessor,
        sourcePath: String,
        filter: EnhancementFilter,
        recipe: EnhancementRecipe,
        destination: File,
    ): Mat {
        val result = enhancer.renderOutput(sourcePath, filter, recipe)
        val output = Imgcodecs.imread(result["path"] as String, Imgcodecs.IMREAD_COLOR)
        assertTrue(!output.empty())
        assertEquals(filter.channelValue, result["pipeline"])
        assertTrue(Imgcodecs.imwrite(destination.path, output))
        return output
    }

    private fun assertDocumentGeometry(corners: List<Double>) {
        assertEquals(8, corners.size)
        val points = corners.chunked(2).map { value -> Point(value[0], value[1]) }
        val area = polygonArea(points)
        assertTrue("The paper must occupy the selected polygon.", area in 0.55..0.88)
        val expected = listOf(
            Point(150.0 / CAPTURE_WIDTH, 120.0 / CAPTURE_HEIGHT),
            Point(1130.0 / CAPTURE_WIDTH, 82.0 / CAPTURE_HEIGHT),
            Point(1210.0 / CAPTURE_WIDTH, 1695.0 / CAPTURE_HEIGHT),
            Point(92.0 / CAPTURE_WIDTH, 1730.0 / CAPTURE_HEIGHT),
        )
        val averageError = points.indices.sumOf { index ->
            val dx = points[index].x - expected[index].x
            val dy = points[index].y - expected[index].y
            kotlin.math.hypot(dx, dy)
        } / points.size
        assertTrue("The detected polygon must follow the paper.", averageError < 0.055)
    }

    private fun assertEnhancementSeparation(
        original: Mat,
        magic: Mat,
        ultra: Mat,
    ) {
        assertEquals(original.size(), magic.size())
        assertEquals(original.size(), ultra.size())
        val magicDifference = meanAbsoluteDifference(original, magic)
        val ultraDifference = meanAbsoluteDifference(original, ultra)
        val routeDifference = meanAbsoluteDifference(magic, ultra)
        assertTrue("Magic Color must visibly alter the source.", magicDifference >= 4.0)
        assertTrue("Ultra must visibly alter the source.", ultraDifference >= 7.0)
        assertTrue("Magic Color and Ultra must remain visually distinct.", routeDifference >= 3.0)
    }

    private fun meanAbsoluteDifference(first: Mat, second: Mat): Double {
        val difference = Mat()
        return try {
            Core.absdiff(first, second, difference)
            Core.sumElems(difference).`val`.sum() /
                max(1.0, difference.total().toDouble() * difference.channels())
        } finally {
            difference.release()
        }
    }

    private fun writeContactSheet(
        original: Mat,
        magic: Mat,
        ultra: Mat,
        output: File,
    ) {
        val panels = listOf(
            labeledPanel(original, "ORIGINAL"),
            labeledPanel(magic, "MAGIC COLOR"),
            labeledPanel(ultra, "ULTRA"),
        )
        val sheet = Mat()
        try {
            Core.hconcat(panels, sheet)
            assertTrue(Imgcodecs.imwrite(output.path, sheet))
        } finally {
            sheet.release()
            panels.forEach(Mat::release)
        }
    }

    private fun labeledPanel(source: Mat, label: String): Mat {
        val scale = COMPARISON_PANEL_WIDTH / source.cols().toDouble()
        val resized = Mat()
        Imgproc.resize(
            source,
            resized,
            Size(COMPARISON_PANEL_WIDTH, source.rows() * scale),
            0.0,
            0.0,
            Imgproc.INTER_AREA,
        )
        val panel = Mat()
        Core.copyMakeBorder(
            resized,
            panel,
            COMPARISON_LABEL_HEIGHT,
            0,
            0,
            0,
            Core.BORDER_CONSTANT,
            Scalar.all(28.0),
        )
        Imgproc.putText(
            panel,
            label,
            Point(18.0, 43.0),
            Imgproc.FONT_HERSHEY_SIMPLEX,
            0.82,
            Scalar.all(245.0),
            2,
            Imgproc.LINE_AA,
        )
        resized.release()
        return panel
    }

    private fun syntheticCapture(): Mat {
        val scene = Mat(
            CAPTURE_HEIGHT.toInt(),
            CAPTURE_WIDTH.toInt(),
            CvType.CV_8UC3,
            Scalar(72.0, 91.0, 108.0),
        )
        Imgproc.rectangle(
            scene,
            Point(18.0, 20.0),
            Point(CAPTURE_WIDTH - 20.0, CAPTURE_HEIGHT - 18.0),
            Scalar(122.0, 134.0, 142.0),
            8,
        )
        val document = Mat(
            DOCUMENT_HEIGHT,
            DOCUMENT_WIDTH,
            CvType.CV_8UC3,
            Scalar(216.0, 224.0, 232.0),
        )
        val shadowOverlay = document.clone()
        Imgproc.ellipse(
            shadowOverlay,
            Point(240.0, 780.0),
            Size(250.0, 660.0),
            -8.0,
            0.0,
            360.0,
            Scalar(124.0, 134.0, 144.0),
            -1,
        )
        Core.addWeighted(document, 0.72, shadowOverlay, 0.28, 0.0, document)
        shadowOverlay.release()
        Imgproc.circle(document, Point(815.0, 420.0), 76, Scalar(185.0, 202.0, 216.0), -1)
        Imgproc.putText(
            document,
            "PATRAM DOCUMENT QUALITY",
            Point(76.0, 165.0),
            Imgproc.FONT_HERSHEY_SIMPLEX,
            1.15,
            Scalar(42.0, 42.0, 42.0),
            3,
            Imgproc.LINE_AA,
        )
        for (line in 0 until 13) {
            val y = 270.0 + (line * 72.0)
            val color = if (line in 7..9) Scalar(122.0, 122.0, 122.0) else Scalar(58.0, 58.0, 58.0)
            Imgproc.putText(
                document,
                "Every document has a story ${line + 1}",
                Point(82.0, y),
                Imgproc.FONT_HERSHEY_SIMPLEX,
                0.72,
                color,
                if (line in 7..9) 1 else 2,
                Imgproc.LINE_AA,
            )
        }
        for (row in 0 until 4) {
            val y = 1230.0 + (row * 42.0)
            Imgproc.line(document, Point(86.0, y), Point(535.0, y), Scalar(78.0, 78.0, 78.0), 2)
            for (column in 0 until 9) {
                val x = 90.0 + (column * 48.0)
                Imgproc.line(document, Point(x, y - 22.0), Point(x + 12.0, y), Scalar(78.0, 78.0, 78.0), 2)
            }
        }
        Imgproc.ellipse(
            document,
            Point(770.0, 1190.0),
            Size(118.0, 70.0),
            -12.0,
            0.0,
            360.0,
            Scalar(34.0, 42.0, 206.0),
            8,
        )
        Imgproc.putText(
            document,
            "APPROVED",
            Point(680.0, 1205.0),
            Imgproc.FONT_HERSHEY_SIMPLEX,
            0.66,
            Scalar(34.0, 42.0, 206.0),
            2,
            Imgproc.LINE_AA,
        )
        val signature = MatOfPoint(
            Point(570.0, 1390.0),
            Point(640.0, 1340.0),
            Point(700.0, 1400.0),
            Point(760.0, 1338.0),
            Point(865.0, 1382.0),
        )
        Imgproc.polylines(
            document,
            listOf(signature),
            false,
            Scalar(172.0, 78.0, 24.0),
            5,
            Imgproc.LINE_AA,
        )
        signature.release()

        val sourceCorners = MatOfPoint2f(
            Point(0.0, 0.0),
            Point(DOCUMENT_WIDTH - 1.0, 0.0),
            Point(DOCUMENT_WIDTH - 1.0, DOCUMENT_HEIGHT - 1.0),
            Point(0.0, DOCUMENT_HEIGHT - 1.0),
        )
        val destinationCorners = MatOfPoint2f(
            Point(150.0, 120.0),
            Point(1130.0, 82.0),
            Point(1210.0, 1695.0),
            Point(92.0, 1730.0),
        )
        val transform = Imgproc.getPerspectiveTransform(sourceCorners, destinationCorners)
        val warped = Mat()
        val sourceMask = Mat(document.size(), CvType.CV_8UC1, Scalar.all(255.0))
        val warpedMask = Mat()
        try {
            Imgproc.warpPerspective(
                document,
                warped,
                transform,
                scene.size(),
                Imgproc.INTER_CUBIC,
                Core.BORDER_CONSTANT,
                Scalar.all(0.0),
            )
            Imgproc.warpPerspective(
                sourceMask,
                warpedMask,
                transform,
                scene.size(),
                Imgproc.INTER_NEAREST,
                Core.BORDER_CONSTANT,
                Scalar.all(0.0),
            )
            warped.copyTo(scene, warpedMask)
            return scene
        } finally {
            warpedMask.release()
            sourceMask.release()
            warped.release()
            transform.release()
            destinationCorners.release()
            sourceCorners.release()
            document.release()
        }
    }

    private fun polygonArea(points: List<Point>): Double {
        var twiceArea = 0.0
        for (index in points.indices) {
            val current = points[index]
            val next = points[(index + 1) % points.size]
            twiceArea += (current.x * next.y) - (next.x * current.y)
        }
        return abs(twiceArea) / 2.0
    }

    private companion object {
        const val CAPTURE_WIDTH = 1300.0
        const val CAPTURE_HEIGHT = 1800.0
        const val DOCUMENT_WIDTH = 1000
        const val DOCUMENT_HEIGHT = 1500
        const val COMPARISON_PANEL_WIDTH = 620.0
        const val COMPARISON_LABEL_HEIGHT = 64
        val ORIGINAL_RECIPE = EnhancementRecipe(
            adaptiveContrast = 0.0,
            adaptiveBrightness = 0.0,
            shadowRemoval = 0.0,
            highlightRecovery = 0.0,
            noiseReduction = 0.0,
            backgroundWhitening = 0.0,
            sharpening = 0.0,
            colorSaturation = 0.0,
            deskewDegrees = 0.0,
        )
        val MAGIC_COLOR_RECIPE = EnhancementRecipe(
            adaptiveContrast = 0.68,
            adaptiveBrightness = 0.44,
            shadowRemoval = 0.66,
            highlightRecovery = 0.50,
            noiseReduction = 0.34,
            backgroundWhitening = 0.70,
            sharpening = 0.42,
            colorSaturation = 0.56,
            deskewDegrees = 0.0,
        )
        val ULTRA_RECIPE = EnhancementRecipe(
            adaptiveContrast = 0.74,
            adaptiveBrightness = 0.50,
            shadowRemoval = 0.74,
            highlightRecovery = 0.62,
            noiseReduction = 0.42,
            backgroundWhitening = 0.76,
            sharpening = 0.55,
            colorSaturation = 0.43,
            deskewDegrees = 0.0,
        )
    }
}
