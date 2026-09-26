package `in`.patram.app.core

import android.content.Context
import `in`.patram.app.data.documents.SessionDocumentRepository
import `in`.patram.app.data.images.OriginalImageStore
import `in`.patram.app.documents.DocumentRepository
import `in`.patram.app.scanner.ScanSessionRepository

/** Small application-scoped composition root. Replace the binding when persistence ships. */
class AppContainer(context: Context) {
    val originalImageStore = OriginalImageStore(context.applicationContext)
    val scanSessionRepository = ScanSessionRepository(originalImageStore)
    val documentRepository: DocumentRepository = SessionDocumentRepository(context.applicationContext, scanSessionRepository)
}
