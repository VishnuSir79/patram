package `in`.patram.app.ui.home

import `in`.patram.app.documents.DocumentSummary

/** Read-only value state. Collections come from repository snapshots and are never mutated. */
data class HomeUiState(
    val query: String = "",
    val isSearchOpen: Boolean = false,
    val hasDocuments: Boolean = false,
    val hasLoadError: Boolean = false,
    val documents: List<DocumentSummary> = emptyList(),
)
