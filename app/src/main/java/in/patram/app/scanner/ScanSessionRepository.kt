package `in`.patram.app.scanner

import `in`.patram.app.data.images.OriginalImageStore
import `in`.patram.app.scanner.model.ScanPage
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/** Session value state with minimal disk recovery, ready to migrate behind a Room repository later. */
class ScanSessionRepository(private val originals: OriginalImageStore) {
    private val mutex = Mutex()
    private val pages = MutableStateFlow<List<ScanPage>>(emptyList())

    fun observePages(): Flow<List<ScanPage>> = flow {
        mutex.withLock { pages.value = originals.acceptedPages() }
        emitAll(pages)
    }

    suspend fun accept(page: ScanPage): ScanPage = mutex.withLock {
        val accepted = originals.accept(page)
        pages.value = (pages.value.filterNot { it.pageId == accepted.pageId } + accepted).sortedByDescending { it.createdAt }
        accepted
    }
}
