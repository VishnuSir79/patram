package `in`.patram.app.documents

import kotlinx.coroutines.flow.Flow

interface DocumentRepository {
    /** Emit immutable snapshots, ordered most recently modified first. Never expose mutable lists. */
    fun observeRecentDocuments(): Flow<List<DocumentSummary>>
}
