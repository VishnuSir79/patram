package `in`.patram.app.data.documents

import `in`.patram.app.documents.DocumentRepository
import `in`.patram.app.documents.DocumentSummary
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOf

/** Foundation-only binding. There is no persistence, write API or fabricated document data. */
internal class EmptyDocumentRepository : DocumentRepository {
    override fun observeRecentDocuments(): Flow<List<DocumentSummary>> = flowOf(emptyList())
}
