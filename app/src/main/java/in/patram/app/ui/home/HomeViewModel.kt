package `in`.patram.app.ui.home

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import `in`.patram.app.documents.DocumentRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.stateIn

class HomeViewModel(
    repository: DocumentRepository,
    private val savedStateHandle: SavedStateHandle,
) : ViewModel() {
    private val query = savedStateHandle.getStateFlow(QUERY_KEY, "")
    private val searchOpen = savedStateHandle.getStateFlow(SEARCH_OPEN_KEY, false)

    val uiState: StateFlow<HomeUiState> = combine(
        repository.observeRecentDocuments(), query, searchOpen,
    ) { documents, query, searchOpen ->
        HomeUiState(
            query = query,
            isSearchOpen = searchOpen,
            hasDocuments = documents.isNotEmpty(),
            documents = documents.filter { it.title.contains(query.trim(), ignoreCase = true) },
        )
    }.catch {
        emit(HomeUiState(query = query.value, isSearchOpen = searchOpen.value, hasLoadError = true))
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = HomeUiState(query = query.value, isSearchOpen = searchOpen.value),
    )

    fun updateQuery(value: String) {
        savedStateHandle[QUERY_KEY] = value
    }

    fun setSearchOpen(open: Boolean) {
        savedStateHandle[SEARCH_OPEN_KEY] = open
        if (!open) savedStateHandle[QUERY_KEY] = ""
    }

    private companion object {
        const val QUERY_KEY = "home.search.query"
        const val SEARCH_OPEN_KEY = "home.search.open"
    }
}
