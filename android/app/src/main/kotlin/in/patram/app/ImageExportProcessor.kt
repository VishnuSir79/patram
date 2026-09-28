package `in`.patram.app

import android.content.ClipData
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService

class ImageExportProcessor(
    private val activity: MainActivity,
    private val executor: ExecutorService,
) {
    private val exportDirectory = File(activity.cacheDir, "patram_image_exports")

    fun shareImages(
        title: String,
        pages: List<Map<String, Any>>,
        result: MethodChannel.Result,
    ) {
        executor.execute {
            try {
                require(pages.isNotEmpty() && pages.size <= MAXIMUM_PAGE_COUNT)
                prepareDirectory()
                val uris = pages.mapIndexed { index, page ->
                    val path = requireNotNull(page["path"] as? String)
                    val quarterTurns = requireNotNull(page["quarterTurns"] as? Int)
                    require(quarterTurns in 0..3)
                    val source = approvedSource(path)
                    val output = File(
                        exportDirectory,
                        "Patram-${index + 1}.jpg",
                    )
                    renderJpeg(source, output, quarterTurns)
                    FileProvider.getUriForFile(
                        activity,
                        "${activity.packageName}.exports",
                        output,
                    )
                }
                activity.runOnUiThread {
                    try {
                        val action = if (uris.size == 1) {
                            Intent.ACTION_SEND
                        } else {
                            Intent.ACTION_SEND_MULTIPLE
                        }
                        val intent = Intent(action).apply {
                            type = "image/jpeg"
                            putExtra(Intent.EXTRA_SUBJECT, title.take(120))
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            if (uris.size == 1) {
                                putExtra(Intent.EXTRA_STREAM, uris.single())
                            } else {
                                putParcelableArrayListExtra(
                                    Intent.EXTRA_STREAM,
                                    ArrayList(uris),
                                )
                            }
                            clipData = ClipData.newUri(
                                activity.contentResolver,
                                title.take(120),
                                uris.first(),
                            ).also { clip ->
                                uris.drop(1).forEach { clip.addItem(ClipData.Item(it)) }
                            }
                        }
                        activity.startActivity(
                            Intent.createChooser(intent, "Share document images"),
                        )
                        result.success(null)
                    } catch (_: Exception) {
                        result.error(
                            "image_export_handoff_failed",
                            "Android could not open the image destination.",
                            null,
                        )
                    }
                }
            } catch (_: Exception) {
                activity.runOnUiThread {
                    result.error(
                        "image_export_failed",
                        "Document images could not be prepared.",
                        null,
                    )
                }
            }
        }
    }

    fun shareText(
        title: String,
        text: String,
        result: MethodChannel.Result,
    ) {
        try {
            require(text.isNotBlank() && text.length <= MAXIMUM_SHARED_TEXT_LENGTH)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_SUBJECT, title.take(120))
                putExtra(Intent.EXTRA_TEXT, text)
            }
            activity.startActivity(Intent.createChooser(intent, "Share recognized text"))
            result.success(null)
        } catch (_: Exception) {
            result.error(
                "text_export_handoff_failed",
                "Android could not open the text destination.",
                null,
            )
        }
    }

    fun close() {
        exportDirectory.listFiles()?.forEach(File::delete)
        exportDirectory.delete()
    }

    private fun prepareDirectory() {
        exportDirectory.listFiles()?.forEach(File::delete)
        check(exportDirectory.exists() || exportDirectory.mkdirs())
    }

    private fun approvedSource(path: String): File {
        val source = File(path).canonicalFile
        val filesRoot = activity.filesDir.canonicalFile
        val cacheRoot = activity.cacheDir.canonicalFile
        require(
            source.isFile &&
                (source.toPath().startsWith(filesRoot.toPath()) ||
                    source.toPath().startsWith(cacheRoot.toPath())),
        )
        return source
    }

    private fun renderJpeg(source: File, output: File, quarterTurns: Int) {
        if (quarterTurns == 0) {
            source.inputStream().use { input ->
                output.outputStream().use(input::copyTo)
            }
            return
        }
        val decoded = requireNotNull(
            BitmapFactory.decodeFile(
                source.path,
                BitmapFactory.Options().apply {
                    inPreferredConfig = Bitmap.Config.ARGB_8888
                },
            ),
        )
        val rotated = if (quarterTurns == 0) {
            decoded
        } else {
            Bitmap.createBitmap(
                decoded,
                0,
                0,
                decoded.width,
                decoded.height,
                Matrix().apply { postRotate(quarterTurns * 90f) },
                true,
            )
        }
        try {
            FileOutputStream(output).use { stream ->
                check(rotated.compress(Bitmap.CompressFormat.JPEG, 95, stream))
            }
        } finally {
            if (rotated !== decoded) {
                rotated.recycle()
            }
            decoded.recycle()
        }
    }

    private companion object {
        const val MAXIMUM_PAGE_COUNT = 1000
        const val MAXIMUM_SHARED_TEXT_LENGTH = 250_000
    }
}
