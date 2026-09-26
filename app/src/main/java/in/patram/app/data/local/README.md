# Room integration boundary

Room runtime is pinned in the version catalog. This phase deliberately has no
database instance, entities, DAO, migrations, schema or writes.

When the document-storage phase is authorized:

1. Define entities and DAOs here; keep them out of UI and domain models.
2. Add Room's Gradle plugin and matching KSP compiler dependency, enable schema
   export into `app/schemas`, and commit exported schemas.
3. Implement `DocumentRepository` in `data/documents`, mapping DAO flows into
   immutable `DocumentSummary` snapshots. Preserve most-recent-first ordering.
4. Bind the implementation in `AppContainer` and add migration tests before a
   schema change. Do not use destructive migration fallback for user documents.
5. Design file lifecycle, deletion, access, backup and document identifiers as
   part of that phase. Phase 2A stores immutable originals and minimal per-page
   recovery JSON through `OriginalImageStore`; migrate those records without
   deleting originals when the document database is introduced.
