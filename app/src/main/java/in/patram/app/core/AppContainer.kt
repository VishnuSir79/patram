package `in`.patram.app.core

import `in`.patram.app.data.documents.EmptyDocumentRepository
import `in`.patram.app.documents.DocumentRepository

/** Small application-scoped composition root. Replace the binding when persistence ships. */
class AppContainer {
    val documentRepository: DocumentRepository = EmptyDocumentRepository()
}
