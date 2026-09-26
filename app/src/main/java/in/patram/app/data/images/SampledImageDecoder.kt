package `in`.patram.app.data.images

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.exifinterface.media.ExifInterface
import java.io.File
import java.io.IOException

class InvalidImageException : IOException("The selected file is not a readable image")

internal data class ImageMetadata(val width: Int, val height: Int, val orientation: Int, val extension: String)

/** Blocking work: callers must use Dispatchers.IO. Never decodes an original at full size. */
internal object SampledImageDecoder {
    fun metadata(file: File): ImageMetadata {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) throw InvalidImageException()
        val extension = when (bounds.outMimeType) {
            "image/jpeg" -> "jpg"
            "image/png" -> "png"
            "image/webp" -> "webp"
            "image/heic", "image/heif" -> "heic"
            "image/avif" -> "avif"
            "image/gif" -> "gif"
            else -> throw InvalidImageException()
        }
        val orientation = try {
            ExifInterface(file).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        } catch (_: IOException) {
            ExifInterface.ORIENTATION_NORMAL // Formats without EXIF still have valid pixels.
        }.takeIf { it in 1..8 } ?: ExifInterface.ORIENTATION_NORMAL
        return ImageMetadata(bounds.outWidth, bounds.outHeight, orientation, extension)
    }

    fun decode(file: File, maxEdge: Int = 1600): Bitmap {
        val metadata = metadata(file)
        var sample = 1
        val limit = maxEdge.coerceIn(128, 2048)
        while (metadata.width / sample > limit || metadata.height / sample > limit) sample *= 2
        val options = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val bitmap = BitmapFactory.decodeFile(file.path, options) ?: throw InvalidImageException()
        val transform = Matrix().apply {
            when (metadata.orientation) {
                2 -> setScale(-1f, 1f)
                3 -> setRotate(180f)
                4 -> setScale(1f, -1f)
                5 -> { setRotate(90f); postScale(-1f, 1f) }
                6 -> setRotate(90f)
                7 -> { setRotate(90f); postScale(1f, -1f) }
                8 -> setRotate(270f)
            }
        }
        if (transform.isIdentity) return bitmap
        return try {
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, transform, true)
        } finally {
            bitmap.recycle() // This untransformed bitmap has never been handed to Compose.
        }
    }
}
