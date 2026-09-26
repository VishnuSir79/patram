package `in`.patram.app.data.images

import android.content.Context
import android.net.Uri
import android.util.AtomicFile
import `in`.patram.app.scanner.model.PageSource
import `in`.patram.app.scanner.model.ScanPage
import `in`.patram.app.scanner.model.StoredPage
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.RandomAccessFile
import java.util.UUID
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import org.json.JSONObject

/** Private originals plus a tiny per-page recovery record; not a document database. */
class OriginalImageStore(context: Context) {
    private val resolver = context.applicationContext.contentResolver
    private val originals = File(context.applicationContext.filesDir, "originals")
    private val records = File(context.applicationContext.filesDir, "scan-session")

    suspend fun captureFile(id: String): File = withContext(Dispatchers.IO) {
        ensureDirectories()
        File(pendingDirectory(), "${safeId(id)}.jpg").also {
            if (!it.createNewFile()) throw IOException("Capture already exists")
        }
    }

    suspend fun finishCapture(id: String, createdAt: Long): ScanPage = withContext(Dispatchers.IO) {
        finalizeImage(id, createdAt, PageSource.CAMERA, File(pendingDirectory(), "${safeId(id)}.jpg"))
    }

    suspend fun importImage(id: String, uri: Uri, createdAt: Long): ScanPage = withContext(Dispatchers.IO) {
        ensureDirectories()
        val temporary = File(pendingDirectory(), "${safeId(id)}.import")
        if (!temporary.createNewFile()) throw IOException("Import already exists")
        resolver.openInputStream(uri)?.use { input ->
            FileOutputStream(temporary).use { output ->
                val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                var copied = 0L
                while (true) {
                    currentCoroutineContext().ensureActive()
                    val count = input.read(buffer)
                    if (count < 0) break
                    copied += count
                    // Bound unknown/untrusted providers; stream to disk, never to an in-memory byte array.
                    if (copied > MAX_IMPORT_BYTES) throw ImageTooLargeException()
                    output.write(buffer, 0, count)
                }
                output.fd.sync()
            }
        } ?: throw InvalidImageException()
        finalizeImage(id, createdAt, PageSource.GALLERY, temporary)
    }

    suspend fun read(id: String): StoredPage? = withContext(Dispatchers.IO) { readRecord(id) }

    suspend fun acceptedPages(): List<ScanPage> = withContext(Dispatchers.IO) {
        ensureDirectories()
        val files = records.listFiles() ?: throw IOException("Page records unavailable")
        files.filter { it.extension == "json" || it.extension == "bak" }
            .map { it.name.removeSuffix(".bak").removeSuffix(".json") }.distinct()
            .mapNotNull { id -> readRecord(id)?.takeIf { it.accepted }?.page }
            .sortedByDescending { it.createdAt }
    }

    suspend fun accept(page: ScanPage): ScanPage = withContext(Dispatchers.IO + NonCancellable) {
        val stored = readRecord(page.pageId) ?: throw IOException("Page record missing")
        if (!File(stored.page.originalImagePath).isFile) throw IOException("Original missing")
        if (!stored.accepted) writeRecord(stored.copy(accepted = true))
        stored.page
    }

    /** Only explicit Retake/Discard may delete a finalized draft. Accepted originals are protected. */
    suspend fun discard(id: String) = withContext(Dispatchers.IO + NonCancellable) {
        val stored = readRecord(id)
        if (stored?.accepted == true) throw IOException("Accepted pages cannot be discarded")
        if (stored != null) {
            val original = File(stored.page.originalImagePath)
            if (original.exists() && !original.delete()) throw IOException("Could not remove draft")
            recordFile(id).delete()
        }
        deletePending(id)
    }

    /** Error/cancellation cleanup never removes a finalized original or recovery record. */
    suspend fun deletePending(id: String) = withContext(Dispatchers.IO + NonCancellable) {
        listOf("jpg", "import").forEach { extension ->
            val file = File(pendingDirectory(), "${safeId(id)}.$extension")
            if (file.exists() && !file.delete()) throw IOException("Could not remove unfinished file")
        }
    }

    private fun finalizeImage(id: String, createdAt: Long, source: PageSource, temporary: File): ScanPage {
        val metadata = SampledImageDecoder.metadata(temporary)
        SampledImageDecoder.decode(temporary, maxEdge = 256).recycle() // Reject undecodable/corrupt image data.
        RandomAccessFile(temporary, "rw").use { it.fd.sync() }
        val original = File(originals, "${safeId(id)}.${metadata.extension}")
        if (original.exists()) throw IOException("Original already exists")
        // Rename on the same private filesystem. Originals are never recompressed or rotated in place.
        if (!temporary.renameTo(original)) throw IOException("Could not preserve original")
        val page = ScanPage(id, original.path, createdAt, source, metadata.width, metadata.height, metadata.orientation)
        try {
            writeRecord(StoredPage(page, accepted = false))
        } catch (error: Exception) {
            // Roll an unpublished draft back into staging for caller cleanup.
            // If the filesystem refuses, preserve bytes instead of deleting an unknown file.
            original.renameTo(temporary)
            throw error
        }
        return page
    }

    private fun writeRecord(stored: StoredPage) {
        ensureDirectories()
        val page = stored.page
        val json = JSONObject().put("version", 1).put("pageId", page.pageId)
            .put("file", File(page.originalImagePath).name).put("createdAt", page.createdAt)
            .put("source", page.source.name).put("width", page.pixelWidth).put("height", page.pixelHeight)
            .put("orientation", page.exifOrientation).put("accepted", stored.accepted)
        val file = recordFile(page.pageId)
        val output = file.startWrite()
        try {
            output.write(json.toString().toByteArray(Charsets.UTF_8))
            file.finishWrite(output) // AtomicFile syncs before publishing the record.
        } catch (error: Exception) {
            file.failWrite(output)
            throw error
        }
    }

    private fun readRecord(id: String): StoredPage? {
        val file = recordFile(id)
        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) return null
        val json = file.openRead().use { JSONObject(it.bufferedReader().readText()) }
        val name = json.getString("file")
        val original = File(originals, name)
        if (original.canonicalFile.parentFile != originals.canonicalFile || !name.startsWith("${safeId(id)}.")) {
            throw IOException("Invalid original path")
        }
        if (json.getString("pageId") != id) throw IOException("Invalid page identifier")
        return StoredPage(
            ScanPage(id, original.path, json.getLong("createdAt"), PageSource.valueOf(json.getString("source")),
                json.getInt("width"), json.getInt("height"), json.getInt("orientation")),
            accepted = json.getBoolean("accepted"),
        )
    }

    private fun ensureDirectories() {
        listOf(originals, pendingDirectory(), records).forEach {
            if (!it.isDirectory && !it.mkdirs()) throw IOException("Private storage unavailable")
        }
    }

    private fun pendingDirectory() = File(originals, ".pending")
    private fun recordFile(id: String) = AtomicFile(File(records, "${safeId(id)}.json"))
    private fun safeId(id: String): String = UUID.fromString(id).toString().also {
        if (it != id) throw IOException("Invalid page identifier")
    }

    private companion object { const val MAX_IMPORT_BYTES = 150L * 1024 * 1024 }
}

class ImageTooLargeException : IOException("Image exceeds the 150 MB import limit")
