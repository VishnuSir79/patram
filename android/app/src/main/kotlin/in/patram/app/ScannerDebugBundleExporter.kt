package `in`.patram.app

import android.content.ContentResolver
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import java.io.File

internal data class ScannerDebugBundleSnapshot(
    val bitmapFiles: Map<String, ByteArray>,
    val ocrText: String,
    val diagnosticsJson: String,
)

internal class ScannerDebugBundleExporter(context: Context) {
    private val resolver: ContentResolver = context.contentResolver

    fun export(
        folderName: String,
        snapshot: ScannerDebugBundleSnapshot,
    ): String {
        require(FOLDER_NAME.matches(folderName))
        val relativePath = "${Environment.DIRECTORY_DOWNLOADS}/PatramDebug/$folderName"
        val inserted = mutableListOf<Uri>()
        return try {
            snapshot.bitmapFiles.forEach { (name, bytes) ->
                inserted += write(
                    relativePath = relativePath,
                    name = name,
                    mimeType = mimeType(name),
                    bytes = bytes,
                )
            }
            inserted += write(
                relativePath = relativePath,
                name = OCR_FILE_NAME,
                mimeType = TEXT_MIME_TYPE,
                bytes = snapshot.ocrText.toByteArray(Charsets.UTF_8),
            )
            inserted += write(
                relativePath = relativePath,
                name = DIAGNOSTICS_FILE_NAME,
                mimeType = JSON_MIME_TYPE,
                bytes = snapshot.diagnosticsJson.toByteArray(Charsets.UTF_8),
            )
            publicFolderPath(folderName)
        } catch (error: Exception) {
            inserted.forEach { uri -> resolver.delete(uri, null, null) }
            throw error
        }
    }

    private fun write(
        relativePath: String,
        name: String,
        mimeType: String,
        bytes: ByteArray,
    ): Uri {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = requireNotNull(
            resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values),
        ) { "Android could not create $name in Downloads." }
        try {
            requireNotNull(resolver.openOutputStream(uri, "w")).use { output ->
                output.write(bytes)
                output.flush()
            }
            resolver.update(
                uri,
                ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                },
                null,
                null,
            )
            return uri
        } catch (error: Exception) {
            resolver.delete(uri, null, null)
            throw error
        }
    }

    @Suppress("DEPRECATION")
    private fun publicFolderPath(folderName: String): String {
        return File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            "PatramDebug/$folderName",
        ).absolutePath
    }

    private fun mimeType(name: String): String = when {
        name.endsWith(".png") -> PNG_MIME_TYPE
        else -> JPEG_MIME_TYPE
    }

    private companion object {
        val FOLDER_NAME = Regex("[0-9]{8}-[0-9]{6}-[0-9]{3}")
        const val OCR_FILE_NAME = "ocr.txt"
        const val DIAGNOSTICS_FILE_NAME = "diagnostics.json"
        const val JPEG_MIME_TYPE = "image/jpeg"
        const val PNG_MIME_TYPE = "image/png"
        const val TEXT_MIME_TYPE = "text/plain"
        const val JSON_MIME_TYPE = "application/json"
    }
}
