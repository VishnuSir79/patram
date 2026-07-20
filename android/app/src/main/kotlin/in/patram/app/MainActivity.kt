package `in`.patram.app

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val visionExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val processor = DocumentVisionProcessor()
        val enhancementProcessor = ImageEnhancementProcessor(filesDir)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DOCUMENT_VISION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            visionExecutor.execute {
                try {
                    val response = when (call.method) {
                        "detectFrame" -> processor.detectFrame(
                            luminance = requireNotNull(call.argument<ByteArray>("luminance")),
                            width = requireNotNull(call.argument<Int>("width")),
                            height = requireNotNull(call.argument<Int>("height")),
                            rowStride = requireNotNull(call.argument<Int>("rowStride")),
                            rotationDegrees = requireNotNull(call.argument<Int>("rotationDegrees")),
                            mirrored = requireNotNull(call.argument<Boolean>("mirrored")),
                        )
                        "detectImage" -> processor.detectImage(
                            path = requireNotNull(call.argument<String>("path")),
                        )
                        "correctPerspective" -> processor.correctPerspective(
                            path = requireNotNull(call.argument<String>("path")),
                            corners = requireNotNull(call.argument<List<Double>>("corners")),
                            quarterTurns = requireNotNull(call.argument<Int>("quarterTurns")),
                        )
                        "renderPreview" -> processor.renderPreview(
                            path = requireNotNull(call.argument<String>("path")),
                            maximumDimension = requireNotNull(
                                call.argument<Int>("maximumDimension"),
                            ),
                        )
                        "enhancePreview" -> enhancementProcessor.renderPreview(
                            path = requireNotNull(call.argument<String>("path")),
                            filter = EnhancementFilter.fromChannel(
                                requireNotNull(call.argument<String>("filter")),
                            ),
                            recipe = enhancementRecipe(call),
                            maximumDimension = requireNotNull(
                                call.argument<Int>("maximumDimension"),
                            ),
                        )
                        "applyEnhancement" -> enhancementProcessor.renderOutput(
                            path = requireNotNull(call.argument<String>("path")),
                            filter = EnhancementFilter.fromChannel(
                                requireNotNull(call.argument<String>("filter")),
                            ),
                            recipe = enhancementRecipe(call),
                        )
                        "discardEnhancement" -> enhancementProcessor.discardOutput(
                            path = requireNotNull(call.argument<String>("path")),
                        )
                        "commitEnhancement" -> enhancementProcessor.commitOutput(
                            path = requireNotNull(call.argument<String>("path")),
                        )
                        else -> null
                    }
                    mainHandler.post {
                        if (response == null) {
                            result.notImplemented()
                        } else {
                            result.success(response)
                        }
                    }
                } catch (_: Exception) {
                    mainHandler.post {
                        result.error(
                            "document_processing_failed",
                            "On-device document processing could not complete.",
                            null,
                        )
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        visionExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun enhancementRecipe(call: io.flutter.plugin.common.MethodCall): EnhancementRecipe {
        return EnhancementRecipe(
            adaptiveContrast = requireNumber(call, "adaptiveContrast"),
            adaptiveBrightness = requireNumber(call, "adaptiveBrightness"),
            shadowRemoval = requireNumber(call, "shadowRemoval"),
            highlightRecovery = requireNumber(call, "highlightRecovery"),
            noiseReduction = requireNumber(call, "noiseReduction"),
            backgroundWhitening = requireNumber(call, "backgroundWhitening"),
            sharpening = requireNumber(call, "sharpening"),
            colorSaturation = requireNumber(call, "colorSaturation"),
            deskewDegrees = requireNumber(call, "deskewDegrees"),
        )
    }

    private fun requireNumber(
        call: io.flutter.plugin.common.MethodCall,
        name: String,
    ): Double {
        return requireNotNull(call.argument<Number>(name)).toDouble()
    }

    private companion object {
        const val DOCUMENT_VISION_CHANNEL = "in.patram.app/document_vision"
    }
}
