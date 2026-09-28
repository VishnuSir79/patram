package `in`.patram.app

import android.content.Intent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.FileProvider
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.io.MemoryUsageSetting
import com.tom_roush.pdfbox.multipdf.PDFMergerUtility
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import java.util.concurrent.ExecutorService

class PdfMergeProcessor(
    private val activity: MainActivity,
    private val executor: ExecutorService,
) {
    private val importDirectory = File(activity.cacheDir, IMPORT_DIRECTORY)
    private val exportDirectory = File(activity.cacheDir, EXPORT_DIRECTORY)
    private var pendingSelection: MethodChannel.Result? = null

    private val selectDocuments = activity.registerForActivityResult(
        ActivityResultContracts.OpenMultipleDocuments(),
    ) { uris ->
        val result = pendingSelection
        pendingSelection = null
        if (result == null) {
            return@registerForActivityResult
        }
        if (uris.isEmpty()) {
            result.success(emptyList<String>())
            return@registerForActivityResult
        }
        executor.execute {
            try {
                require(uris.size <= MAXIMUM_SOURCE_COUNT)
                resetDirectory(importDirectory)
                var totalBytes = 0L
                val paths = uris.map { uri ->
                    val output = File(importDirectory, "${UUID.randomUUID()}.pdf")
                    activity.contentResolver.openInputStream(uri).use { input ->
                        requireNotNull(input)
                        output.outputStream().buffered().use { destination ->
                            val copied = input.copyTo(
                                destination,
                                COPY_BUFFER_SIZE,
                            )
                            totalBytes += copied
                            require(totalBytes <= MAXIMUM_TOTAL_BYTES)
                        }
                    }
                    output.canonicalPath
                }
                activity.runOnUiThread { result.success(paths) }
            } catch (_: Exception) {
                resetDirectory(importDirectory)
                activity.runOnUiThread {
                    result.error(
                        "pdf_merge_source_failed",
                        "The selected PDFs could not be opened.",
                        null,
                    )
                }
            }
        }
    }

    fun selectPdfs(result: MethodChannel.Result) {
        if (pendingSelection != null) {
            result.error(
                "pdf_merge_picker_busy",
                "Another PDF selection is active.",
                null,
            )
            return
        }
        pendingSelection = result
        selectDocuments.launch(arrayOf(PDF_MIME_TYPE))
    }

    fun merge(paths: List<String>, result: MethodChannel.Result) {
        executor.execute {
            try {
                require(paths.size in 2..MAXIMUM_SOURCE_COUNT)
                PDFBoxResourceLoader.init(activity.applicationContext)
                resetDirectory(exportDirectory)
                val sources = paths.map(::validatedImport)
                val output = File(exportDirectory, "Patram-Merged.pdf")
                FileOutputStream(output).use { destination ->
                    PDFMergerUtility().apply {
                        sources.forEach(::addSource)
                        destinationStream = destination
                        mergeDocuments(MemoryUsageSetting.setupTempFileOnly())
                    }
                }
                require(output.isFile && output.length() > 0)
                activity.runOnUiThread { result.success(output.canonicalPath) }
            } catch (_: Exception) {
                activity.runOnUiThread {
                    result.error(
                        "pdf_merge_failed",
                        "The PDFs could not be merged.",
                        null,
                    )
                }
            }
        }
    }

    fun share(path: String, result: MethodChannel.Result) {
        try {
            val output = validatedExport(path)
            val uri = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.exports",
                output,
            )
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = PDF_MIME_TYPE
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(Intent.createChooser(intent, "Share merged PDF"))
            result.success(null)
        } catch (_: Exception) {
            result.error(
                "pdf_merge_share_failed",
                "Android could not open the PDF destination.",
                null,
            )
        }
    }

    fun clearTemporaryFiles() {
        resetDirectory(importDirectory)
        resetDirectory(exportDirectory)
    }

    fun close() {
        pendingSelection?.error(
            "pdf_merge_picker_interrupted",
            "PDF selection was interrupted.",
            null,
        )
        pendingSelection = null
        importDirectory.deleteRecursively()
        exportDirectory.deleteRecursively()
    }

    private fun validatedImport(path: String): File {
        return validatedChild(importDirectory, path)
    }

    private fun validatedExport(path: String): File {
        return validatedChild(exportDirectory, path)
    }

    private fun validatedChild(root: File, path: String): File {
        val canonicalRoot = root.canonicalFile
        val file = File(path).canonicalFile
        require(
            file.isFile &&
                file.toPath().startsWith(canonicalRoot.toPath()),
        )
        return file
    }

    private fun resetDirectory(directory: File) {
        directory.deleteRecursively()
        check(directory.mkdirs())
    }

    private companion object {
        const val PDF_MIME_TYPE = "application/pdf"
        const val IMPORT_DIRECTORY = "patram_pdf_merge_import"
        const val EXPORT_DIRECTORY = "patram_pdf_merge_export"
        const val COPY_BUFFER_SIZE = 1024 * 1024
        const val MAXIMUM_SOURCE_COUNT = 50
        const val MAXIMUM_TOTAL_BYTES = 512L * 1024L * 1024L
    }
}
