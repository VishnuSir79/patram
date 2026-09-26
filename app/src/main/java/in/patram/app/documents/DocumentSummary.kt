package `in`.patram.app.documents

/** UI/domain metadata; intentionally independent of future Room entities and file formats. */
data class DocumentSummary(
    val id: String,
    val title: String,
    val pageCount: Int,
)
