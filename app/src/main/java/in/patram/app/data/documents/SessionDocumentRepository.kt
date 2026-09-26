package `in`.patram.app.data.documents

import android.content.Context
import `in`.patram.app.R
import `in`.patram.app.documents.DocumentRepository
import `in`.patram.app.documents.DocumentSummary
import `in`.patram.app.scanner.ScanSessionRepository
import java.text.DateFormat
import java.util.Date
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

/** Each accepted photo is a single session page, not a assembled multi-page document yet. */
internal class SessionDocumentRepository(context: Context, private val session: ScanSessionRepository) : DocumentRepository {
    private val resources = context.applicationContext.resources
    override fun observeRecentDocuments(): Flow<List<DocumentSummary>> = session.observePages().map { pages ->
        val dates = DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT)
        pages.map { page ->
            DocumentSummary(page.pageId, resources.getString(R.string.saved_page_title, dates.format(Date(page.createdAt))), 1)
        }
    }
}
