package `in`.patram.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.ExecutorService

class BackupDocumentProcessor(
    private val activity: FlutterFragmentActivity,
    private val executor: ExecutorService,
    private val mainHandler: Handler,
) {
    private var pendingSave: PendingSave? = null
    private var pendingOpen: MethodChannel.Result? = null

    private val createDocument = activity.registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) { response ->
        val pending = pendingSave
        pendingSave = null
        if (pending == null) {
            return@registerForActivityResult
        }
        val uri = response.data?.data
        if (response.resultCode != Activity.RESULT_OK || uri == null) {
            pending.result.success(null)
            return@registerForActivityResult
        }
        executor.execute {
            try {
                val source = validatedBackupFile(pending.sourcePath)
                activity.contentResolver.openOutputStream(uri, "w").use { output ->
                    requireNotNull(output)
                    source.inputStream().buffered().use { input ->
                        input.copyTo(output, COPY_BUFFER_SIZE)
                    }
                    output.flush()
                }
                retainGrant(uri, response.data)
                mainHandler.post { pending.result.success(uri.toString()) }
            } catch (_: Exception) {
                mainHandler.post {
                    pending.result.error(
                        "backup_destination_unavailable",
                        "The encrypted backup could not be written to that destination.",
                        null,
                    )
                }
            }
        }
    }

    private val openDocument = activity.registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) { response ->
        val result = pendingOpen
        pendingOpen = null
        if (result == null) {
            return@registerForActivityResult
        }
        val uri = response.data?.data
        if (response.resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return@registerForActivityResult
        }
        executor.execute {
            var output: File? = null
            try {
                val root = File(activity.cacheDir, IMPORT_DIRECTORY).apply {
                    mkdirs()
                }
                val destinationFile = File(root, "${UUID.randomUUID()}.ptrb")
                output = destinationFile
                activity.contentResolver.openInputStream(uri).use { input ->
                    requireNotNull(input)
                    destinationFile.outputStream().buffered().use { destination ->
                        input.copyTo(destination, COPY_BUFFER_SIZE)
                        destination.flush()
                    }
                }
                retainGrant(uri, response.data)
                val path = destinationFile.canonicalPath
                mainHandler.post { result.success(path) }
            } catch (_: Exception) {
                output?.delete()
                mainHandler.post {
                    result.error(
                        "backup_source_unavailable",
                        "The selected encrypted backup could not be opened.",
                        null,
                    )
                }
            }
        }
    }

    fun saveArchive(
        sourcePath: String,
        suggestedName: String,
        result: MethodChannel.Result,
    ) {
        if (pendingSave != null || pendingOpen != null) {
            result.error(
                "backup_picker_busy",
                "Another backup destination request is active.",
                null,
            )
            return
        }
        try {
            validatedBackupFile(sourcePath)
        } catch (_: Exception) {
            result.error(
                "backup_invalid_source",
                "The encrypted backup source is invalid.",
                null,
            )
            return
        }
        pendingSave = PendingSave(sourcePath, result)
        createDocument.launch(
            Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = BACKUP_MIME_TYPE
                putExtra(Intent.EXTRA_TITLE, safeName(suggestedName))
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                )
            },
        )
    }

    fun selectArchive(result: MethodChannel.Result) {
        if (pendingSave != null || pendingOpen != null) {
            result.error(
                "backup_picker_busy",
                "Another backup destination request is active.",
                null,
            )
            return
        }
        pendingOpen = result
        openDocument.launch(
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = BACKUP_MIME_TYPE
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                )
            },
        )
    }

    fun close() {
        pendingSave?.result?.error(
            "backup_picker_interrupted",
            "The backup destination request was interrupted.",
            null,
        )
        pendingOpen?.error(
            "backup_picker_interrupted",
            "The backup source request was interrupted.",
            null,
        )
        pendingSave = null
        pendingOpen = null
    }

    private fun validatedBackupFile(sourcePath: String): File {
        val root = File(activity.cacheDir, ARCHIVE_DIRECTORY).canonicalFile
        val source = File(sourcePath).canonicalFile
        require(source.isFile)
        require(source.path.startsWith("${root.path}${File.separator}"))
        return source
    }

    private fun retainGrant(uri: Uri, data: Intent?) {
        val grantedFlags = data?.flags ?: return
        try {
            when {
                grantedFlags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0 &&
                    grantedFlags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION != 0 ->
                    activity.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                    )
                grantedFlags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0 ->
                    activity.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                grantedFlags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION != 0 ->
                    activity.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                    )
                else -> return
            }
        } catch (_: SecurityException) {
            // A one-time document grant is sufficient for this explicit handoff.
        }
    }

    private fun safeName(value: String): String {
        val normalized = value
            .replace(Regex("[^A-Za-z0-9._ -]"), "-")
            .trim()
            .take(96)
        val base = normalized.ifBlank { "Patram-Backup" }
        return if (base.endsWith(".ptrb", ignoreCase = true)) base else "$base.ptrb"
    }

    private data class PendingSave(
        val sourcePath: String,
        val result: MethodChannel.Result,
    )

    private companion object {
        const val BACKUP_MIME_TYPE = "application/vnd.patram.backup"
        const val ARCHIVE_DIRECTORY = "patram_backup_v1"
        const val IMPORT_DIRECTORY = "patram_backup_import_v1"
        const val COPY_BUFFER_SIZE = 1024 * 1024
    }
}
