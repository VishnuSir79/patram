package `in`.patram.app.scanner.model

enum class PageSource { CAMERA, GALLERY }

/** The original is immutable. Future crop/filter recipes must produce separate derivatives. */
data class ScanPage(
    val pageId: String,
    val originalImagePath: String,
    val createdAt: Long,
    val source: PageSource,
    val pixelWidth: Int,
    val pixelHeight: Int,
    val exifOrientation: Int,
)

data class StoredPage(val page: ScanPage, val accepted: Boolean)
