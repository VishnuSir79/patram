package `in`.patram.app

import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private val cameraAnalysisExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val visionExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var developerScannerLabProcessor: DeveloperScannerLabProcessor? = null
    private var ocrProcessor: OcrProcessor? = null
    private var imageEnhancementProcessor: ImageEnhancementProcessor? = null
    private var secureStorageProcessor: SecureStorageProcessor? = null
    private var backupDocumentProcessor: BackupDocumentProcessor? = null
    private var imageExportProcessor: ImageExportProcessor? = null
    private var pdfMergeProcessor: PdfMergeProcessor? = null
    private var playIntegrityProcessor: PlayIntegrityProcessor? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applySecureContentPolicy(secureContent = false)
        backupDocumentProcessor = BackupDocumentProcessor(
            this,
            visionExecutor,
            mainHandler,
        )
        imageExportProcessor = ImageExportProcessor(this, visionExecutor)
        pdfMergeProcessor = PdfMergeProcessor(this, visionExecutor)
        playIntegrityProcessor = PlayIntegrityProcessor(this)
    }

    private fun applySecureContentPolicy(secureContent: Boolean) {
        if (secureContent) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val processor = DocumentVisionProcessor()
        val enhancementProcessor = ImageEnhancementProcessor(filesDir)
        val storageProcessor = SecureStorageProcessor(this)
        imageEnhancementProcessor = enhancementProcessor
        secureStorageProcessor = storageProcessor
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DOCUMENT_VISION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val executor = if (call.method == "detectFrame") {
                cameraAnalysisExecutor
            } else {
                visionExecutor
            }
            executor.execute {
                try {
                    val response = when (call.method) {
                        "detectFrame" -> processor.detectFrame(
                            luminance = requireNotNull(call.argument<ByteArray>("luminance")),
                            width = requireNotNull(call.argument<Int>("width")),
                            height = requireNotNull(call.argument<Int>("height")),
                            rowStride = requireNotNull(call.argument<Int>("rowStride")),
                            rotationDegrees = requireNotNull(call.argument<Int>("rotationDegrees")),
                            mirrored = requireNotNull(call.argument<Boolean>("mirrored")),
                            regionHint = call.argument<List<Double>>("regionHint"),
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
        if (BuildConfig.DEBUG) {
            val labProcessor = DeveloperScannerLabProcessor(
                processor,
                enhancementProcessor,
                ScannerDebugBundleExporter(applicationContext),
            )
            developerScannerLabProcessor = labProcessor
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                DEVELOPER_SCANNER_LAB_CHANNEL,
            ).setMethodCallHandler { call, result ->
                visionExecutor.execute {
                    try {
                        val response: Any? = when (call.method) {
                            "loadSource" -> labProcessor.loadSource(
                                requireNotNull(call.argument<String>("path")),
                            )
                            "analyzeGeometry" -> labProcessor.analyzeGeometry(
                                methodArguments(call),
                            )
                            "enhance" -> labProcessor.enhance(methodArguments(call))
                            "exportDebugBundle" -> labProcessor.exportDebugBundle(
                                methodArguments(call),
                            )
                            "clear" -> {
                                labProcessor.clear()
                                true
                            }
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
                                "developer_scanner_lab_failed",
                                "Scanner Lab processing could not complete.",
                                null,
                            )
                        }
                    }
                }
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            IMAGE_EXPORT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val exports = imageExportProcessor
            if (exports == null) {
                result.error(
                    "image_export_unavailable",
                    "The Android image export service is unavailable.",
                    null,
                )
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "shareImages" -> exports.shareImages(
                        title = requireNotNull(call.argument<String>("title")),
                        pages = requireNotNull(
                            call.argument<List<Map<String, Any>>>("pages"),
                        ),
                        result = result,
                    )
                    "shareText" -> exports.shareText(
                        title = requireNotNull(call.argument<String>("title")),
                        text = requireNotNull(call.argument<String>("text")),
                        result = result,
                    )
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error(
                    "image_export_invalid_arguments",
                    "The image export request was invalid.",
                    null,
                )
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PDF_MERGE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val pdfMerge = pdfMergeProcessor
            if (pdfMerge == null) {
                result.error(
                    "pdf_merge_unavailable",
                    "The Android PDF merge service is unavailable.",
                    null,
                )
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "selectPdfs" -> pdfMerge.selectPdfs(result)
                    "mergePdfs" -> pdfMerge.merge(
                        paths = requireNotNull(call.argument<List<String>>("paths")),
                        result = result,
                    )
                    "sharePdf" -> pdfMerge.share(
                        path = requireNotNull(call.argument<String>("path")),
                        result = result,
                    )
                    "clearTemporaryFiles" -> {
                        pdfMerge.clearTemporaryFiles()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error(
                    "pdf_merge_invalid_arguments",
                    "The PDF merge request was invalid.",
                    null,
                )
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            OCR_CHANNEL,
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "recognizePage" -> getOrCreateOcrProcessor().recognizePage(
                        requestId = requireNotNull(call.argument<String>("requestId")),
                        path = requireNotNull(call.argument<String>("path")),
                        rotationDegrees = requireNotNull(
                            call.argument<Int>("rotationDegrees"),
                        ),
                        onSuccess = { output ->
                            mainHandler.post { result.success(output) }
                        },
                        onFailure = { code ->
                            mainHandler.post {
                                result.error(
                                    code,
                                    "On-device text recognition could not complete.",
                                    null,
                                )
                            }
                        },
                    )
                    "cancelOcr" -> {
                        val requestId = requireNotNull(
                            call.argument<String>("requestId"),
                        )
                        val cancelled = ocrProcessor?.cancel(requestId) ?: false
                        result.success(cancelled)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error(
                    "ocr_invalid_arguments",
                    "The text recognition request was invalid.",
                    null,
                )
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SECURE_STORAGE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            visionExecutor.execute {
                try {
                    val response: Any? = when (call.method) {
                        "protectFile" -> storageProcessor.protectFile(
                            sourcePath = requireNotNull(call.argument<String>("sourcePath")),
                            assetId = requireNotNull(call.argument<String>("assetId")),
                            deleteSource = call.argument<Boolean>("deleteSource") ?: true,
                        )
                        "materializeFile" -> storageProcessor.materializeFile(
                            requireNotNull(call.argument<String>("assetId")),
                        )
                        "writeRecord" -> {
                            storageProcessor.writeRecord(
                                recordId = requireNotNull(call.argument<String>("recordId")),
                                value = requireNotNull(call.argument<String>("value")),
                            )
                            true
                        }
                        "readRecord" -> storageProcessor.readRecord(
                            requireNotNull(call.argument<String>("recordId")),
                        )
                        "deleteAsset" -> {
                            storageProcessor.deleteAsset(
                                requireNotNull(call.argument<String>("assetId")),
                            )
                            true
                        }
                        "deleteRecord" -> {
                            storageProcessor.deleteRecord(
                                requireNotNull(call.argument<String>("recordId")),
                            )
                            true
                        }
                        "clearDecryptedFiles" -> {
                            storageProcessor.clearDecryptedFiles()
                            true
                        }
                        "eraseAll" -> {
                            storageProcessor.eraseAll()
                            true
                        }
                        else -> null
                    }
                    mainHandler.post {
                        if (response == null && call.method != "readRecord") {
                            result.notImplemented()
                        } else {
                            result.success(response)
                        }
                    }
                } catch (_: Exception) {
                    mainHandler.post {
                        result.error(
                            "secure_storage_failed",
                            "Encrypted local storage could not complete.",
                            null,
                        )
                    }
                }
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BACKUP_DOCUMENT_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val backupDocuments = backupDocumentProcessor
            if (backupDocuments == null) {
                result.error(
                    "backup_documents_unavailable",
                    "The Android document service is unavailable.",
                    null,
                )
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "saveArchive" -> backupDocuments.saveArchive(
                        sourcePath = requireNotNull(call.argument<String>("sourcePath")),
                        suggestedName = requireNotNull(call.argument<String>("suggestedName")),
                        result = result,
                    )
                    "selectArchive" -> backupDocuments.selectArchive(result)
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error(
                    "backup_documents_invalid_arguments",
                    "The backup document request was invalid.",
                    null,
                )
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLAY_INTEGRITY_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val integrity = playIntegrityProcessor
            if (integrity == null) {
                result.error(
                    "play_integrity_unavailable",
                    "Google Play Integrity is unavailable.",
                    null,
                )
                return@setMethodCallHandler
            }
            try {
                val cloudProjectNumber = requireNotNull(
                    call.argument<Number>("cloudProjectNumber"),
                ).toLong()
                when (call.method) {
                    "prepare" -> integrity.prepare(
                        cloudProjectNumber = cloudProjectNumber,
                        onSuccess = { mainHandler.post { result.success(null) } },
                        onFailure = { code ->
                            mainHandler.post {
                                result.error(
                                    "play_integrity_prepare_failed",
                                    "Google Play Integrity preparation failed.",
                                    code,
                                )
                            }
                        },
                    )
                    "requestToken" -> integrity.requestToken(
                        cloudProjectNumber = cloudProjectNumber,
                        requestHash = requireNotNull(
                            call.argument<String>("requestHash"),
                        ),
                        onSuccess = { token ->
                            mainHandler.post { result.success(token) }
                        },
                        onFailure = { code ->
                            mainHandler.post {
                                result.error(
                                    "play_integrity_request_failed",
                                    "Google Play Integrity request failed.",
                                    code,
                                )
                            }
                        },
                    )
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error(
                    "play_integrity_invalid_arguments",
                    "The Google Play Integrity request was invalid.",
                    null,
                )
            }
        }
    }

    @Synchronized
    private fun getOrCreateOcrProcessor(): OcrProcessor {
        return ocrProcessor ?: OcrProcessor().also { ocrProcessor = it }
    }

    override fun onDestroy() {
        developerScannerLabProcessor?.clear()
        developerScannerLabProcessor = null
        ocrProcessor?.close()
        ocrProcessor = null
        imageEnhancementProcessor?.close()
        imageEnhancementProcessor = null
        secureStorageProcessor?.clearDecryptedFiles()
        secureStorageProcessor = null
        backupDocumentProcessor?.close()
        backupDocumentProcessor = null
        imageExportProcessor?.close()
        imageExportProcessor = null
        pdfMergeProcessor?.close()
        pdfMergeProcessor = null
        playIntegrityProcessor?.close()
        playIntegrityProcessor = null
        cameraAnalysisExecutor.shutdownNow()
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

    private fun methodArguments(
        call: io.flutter.plugin.common.MethodCall,
    ): Map<String, Any?> {
        val arguments = requireNotNull(call.arguments as? Map<*, *>)
        return arguments.entries.associate { entry ->
            requireNotNull(entry.key as? String) to entry.value
        }
    }

    private companion object {
        const val DOCUMENT_VISION_CHANNEL = "in.patram.app/document_vision"
        const val OCR_CHANNEL = "in.patram.app/ocr"
        const val DEVELOPER_SCANNER_LAB_CHANNEL =
            "in.patram.app/developer_scanner_lab"
        const val SECURE_STORAGE_CHANNEL = "in.patram.app/secure_storage"
        const val BACKUP_DOCUMENT_CHANNEL = "in.patram.app/backup_documents"
        const val IMAGE_EXPORT_CHANNEL = "in.patram.app/image_export"
        const val PDF_MERGE_CHANNEL = "in.patram.app/pdf_merge"
        const val PLAY_INTEGRITY_CHANNEL = "in.patram.app/play_integrity"
    }
}
