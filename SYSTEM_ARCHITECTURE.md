# System Architecture — Patram (पत्रम्)

**Architecture Version:** 1.0  
**Date:** 17 July 2026  
**Status:** High-level architecture for the Google Play MVP  
**Product:** Android mobile application  
**Authority:** [Product Constitution v1.1](./PRODUCT_CONSTITUTION.md), [Product Principles v1.0](./PRODUCT_PRINCIPLES.md), and [PRD v1.1](./PRODUCT_REQUIREMENTS_DOCUMENT.md), all frozen for this architecture

## Document Purpose

This document defines the complete high-level system architecture for Patram v1. It establishes system shape, ownership boundaries, dependency direction, data movement, failure behavior, trust boundaries, and deliberate extension seams. It does not define UI styling, framework-specific classes, database tables, or implementation code.

The architecture serves one product loop:

> **Scan → OCR → Review/Edit Text → Suggested Title → Save → Find → View → Export, Back Up, Restore, or Delete.**

Anything that does not protect or complete that loop is outside the MVP architecture.

## Binding Architecture Invariants

These rules are non-negotiable for Patram v1:

1. Patram is one installable, local-first Android application. It has no Patram backend, account service, document server, remote feature service, or web client.
2. The Play release must not declare `android.permission.INTERNET`, including through a transitive dependency or merged manifest.
3. Document images, reviewed text, titles, thumbnails, indexes, drafts, and keys remain inside protected app-private storage unless the user explicitly initiates PDF export or encrypted-backup handoff through an Android system surface.
4. Local Only is the default. Encrypted Backup is manual, optional, passphrase-protected, and user-controlled. It is not synchronization or Patram cloud storage.
5. OCR runs entirely on-device with the required Latin and Devanagari models available at first use. OCR output is never authoritative until the user has had a meaningful opportunity to review and edit it.
6. No document becomes visible as saved or searchable until image review, OCR, text review, title review, and atomic commit have completed.
7. The scanned page image remains the visual source of truth. Recognized and edited text is a user-controlled retrieval and export layer; it never silently replaces the image.
8. All persistent document content and derived content are encrypted at rest. All access to decrypted content passes through the vault and, when enabled, the device-authenticated session gate.
9. Search indexes, thumbnails, and other derivatives are rebuildable from authoritative local records. Their corruption must not destroy the document.
10. A failed, interrupted, cancelled, or low-storage operation preserves the last valid state and never exposes a partially committed document as complete.
11. Processing is page-bounded, stream-oriented, cancellable, and measured on the PRD benchmark devices. The architecture does not assume high-end hardware or unlimited memory.
12. Android system surfaces mediate camera permission, device authentication, document destinations, Sharesheet handoff, and external browser navigation. Patram does not recreate trusted platform responsibilities.
13. No module may collect content analytics, behavioral profiles, search queries, filenames, titles, OCR text, or document images.
14. The architecture supports the tested MVP boundary of 1–25 pages per document and 100 documents / 500 pages. It makes no 1,000-document promise and carries no infrastructure for imaginary scale.

---

## 1. System Overview

Patram v1 is a **local-first modular monolith**. All product behavior ships in one Android application package and normally runs in one application process. The system is internally divided into strict modules, but it has no independently deployed service and no direct network edge.

This shape is intentional:

- it matches the account-free, offline MVP;
- it keeps the privacy claim technically verifiable;
- it minimizes operational and dependency failure modes;
- it makes cross-module transactions and recovery practical on a single device; and
- it leaves clean seams for proven future needs without charging v1 users for speculative infrastructure.

The application is organized around an inward dependency model:

```mermaid
flowchart TB
    U["User"] --> P["Presentation and accessibility"]
    P --> A["Application workflows"]
    A --> D["Domain rules and state"]

    A --> CP["Capability ports"]
    CP --> C["Capture and image adapters"]
    CP --> O["On-device OCR adapter"]
    CP --> V["Encrypted vault and search adapters"]
    CP --> X["PDF export adapter"]
    CP --> B["Encrypted backup adapter"]
    CP --> S["Android security and system-surface adapters"]

    C --> CAM["Android camera capability"]
    S --> AUTH["Android authentication and Keystore"]
    X --> DOCS["System document destination / Sharesheet"]
    B --> SAF["System Create/Open Document"]

    V --> LOCAL["App-private encrypted storage"]

    N["No Patram network boundary"]
```

The application layer coordinates work. The domain layer owns rules and valid state transitions. Capability ports describe what a workflow needs without knowing which library or Android API supplies it. Infrastructure and platform adapters implement those ports. The app composition boundary is the only place allowed to connect concrete adapters to inward-facing contracts.

### Runtime shape

- **Foreground, user-driven work:** capture, OCR, text review, search, export, backup, restore, and deletion begin from an explicit user action.
- **Resumable local work:** capture-to-save state is persisted as an encrypted draft at safe checkpoints so ordinary interruption or process recreation does not destroy work.
- **No periodic background system:** v1 has no synchronization, automatic backup, polling, scheduled OCR, or background analytics. Trash expiry and cleanup run during suitable app execution.
- **Bounded heavy work:** OCR, image processing, PDF generation, archive encryption, and restore use bounded worker execution with cancellation checkpoints and page-at-a-time memory limits.
- **System-mediated external work:** Patram prepares or consumes content locally; Android mediates the selected external destination. Patram reports only the part it can verify.

### Architectural source of truth

The authoritative local document is the combination of:

- ordered saved page images;
- final page-level reviewed text;
- the approved title;
- creation and lifecycle metadata; and
- integrity metadata needed to detect incomplete or corrupted state.

Search indexes, snippets, thumbnails, progress estimates, and backup status are derived state. They may be rebuilt or discarded without changing the authoritative document.

## 2. Architectural Goals

### 2.1 Preserve user work before optimizing convenience

Every mutating workflow must have an explicit commit boundary, a recoverable pre-commit state, and deterministic startup recovery. Process death, cancellation, low storage, or a dependency failure must yield either the prior valid state or a recoverable draft—not a plausible-looking corrupt record.

### 2.2 Make privacy a property of the system

Privacy must not depend on a setting, server promise, or user expertise. No network permission exists. Data is minimized, stored privately, encrypted at rest, excluded from Android automatic backup, absent from logs, and handed outside the process only after an explicit system-mediated user action.

### 2.3 Keep machine output subordinate to the user

OCR and the title suggestion are assistive transformations, not decisions. Architecture must preserve page association, surface failures and uncertainty, permit correction, and prevent unreviewed output from entering saved search or export state.

### 2.4 Meet performance on ordinary devices

The 25-page maximum must be feasible within the PRD time, memory, battery, storage, and cancellation budgets on BD-1. Large documents are processed incrementally. No design may require loading all full-resolution pages or the complete collection into memory.

### 2.5 Make failure visible, contained, and recoverable

Errors cross modules as stable, non-content failure categories. Each application workflow decides what is preserved, what may be retried, and what the user must understand. Raw library exceptions never reach the UI or logs with user content attached.

### 2.6 Keep the system explainable and teachable

Each module has one owner and one reason to change. Business rules do not hide in UI, storage, or SDK callbacks. Platform and third-party behavior is isolated behind replaceable adapters. The architecture favors obvious control flow over clever reuse.

### 2.7 Permit evidence-led change without premature systems

The design includes narrow ports around sources, OCR, search, export, backup format, and Android capabilities. These are replacement seams, not dormant features. v1 ships no sync engine, account abstraction, remote repository, payment system, or generalized AI platform.

## 3. Architectural Constraints

### Product and scope constraints

- Android phones only for v1; minimum Android 10 and launch target Android 16.
- One primary Library destination and the nine PRD screens; no extra navigation shell.
- One to 25 captured pages per document.
- Printed Latin and Devanagari OCR only; no handwriting, generative AI, classification, field extraction, translation, or semantic search.
- Search over approved title and final reviewed text only.
- Post-save title editing is allowed; post-save page or OCR text editing is not.
- One-document searchable PDF export only.
- Local Trash with 30-day retention, restore, immediate permanent deletion, and Erase All.
- Optional manual encrypted collection backup and replacement restore; no partial merge, automatic backup, background transfer, or sync.
- Free, account-free, ad-free launch; no monetization or entitlement architecture in v1.

### Privacy and platform constraints

- No `INTERNET`, broad media, or all-files permission.
- No advertising, analytics, remote crash-reporting, account, cloud, or network-capable product SDK.
- Camera permission, if needed, is requested only when capture begins.
- Export and backup use Android system-selected destinations with the narrowest available URI grants.
- Privacy policy and support links open in the system browser; Patram itself performs no web request.
- Android automatic backup excludes the vault, drafts, indexes, keys, thumbnails, sensitive preferences, and temporary material.
- The target audience is 13+; data design must remain appropriate to declared teen audiences and must not add age profiling.

### Quality constraints

- Initial Play-delivered download size must remain at or below 40 MB on the reference architecture.
- Peak memory during 25-page processing must remain at or below 300 MB on BD-1.
- The exact PRD NFR-04 operation budgets and NFR-06 battery ceiling are architecture gates, not later optimization targets.
- Core flows must work from first launch in airplane mode with no runtime model download.
- English and Hindi are complete first-class interface resources; mixed Latin and Devanagari user content must remain Unicode-safe.
- Core flows must support TalkBack, 200% font scaling, 48 × 48 dp targets, accessible contrast, predictable focus, reduced motion, and native Android navigation.
- No production release may contain an unresolved high or critical security or data-integrity risk.

### Architecture constraints

- The product is a modular monolith, not microservices and not a collection of autonomous local services.
- Domain and application behavior must remain independent of UI toolkit, storage engine, OCR vendor, camera library, and document provider.
- All long-running operations are cancellable and expose honest progress after one second.
- No library may receive direct access to more user data or Android capability than its adapter requires.
- Third-party dependencies must be pinned, inventoried, license-reviewed, vulnerability-reviewed, offline-tested, and replaceable at a declared boundary.

## 4. Module Boundaries

A module is a logical and build-time ownership boundary inside the single application. It is not an independently deployed service. Modules expose small contracts and keep their persistence or SDK details private.

| Module | Owns | Exposes | Must not own |
|---|---|---|---|
| **App Shell & Composition** | Startup order, dependency assembly, global lifecycle routing, locale bootstrap, release configuration | Application entry and wiring | Business rules, document data, direct feature behavior |
| **Onboarding & Settings** | First-run state, language choice, backup-strategy choice, factual privacy/storage settings | Onboarding and settings intents | Document access, archive cryptography, system-provider internals |
| **Access Control** | Locked/unlocked session state, foreground timeout, recents shielding, device-authentication policy | Session authorization decisions | Separate Patram password/PIN, document storage, biometric implementation details |
| **Capture Workflow** | Capture session, page count, draft progression, cancellation intent | Ordered raw page references and capture state | OCR, saved documents, search, permanent storage |
| **Page Preparation** | Boundary proposal, crop/orientation corrections, page ordering, Original/Enhanced rendering rules, quality signals | Reviewed page specifications and prepared page assets | Text recognition, title selection, search indexing |
| **OCR & Text Review** | OCR orchestration, page association, recognition status/confidence, editable reviewed text, deterministic title suggestion | Reviewed page text and approved title candidate | Saved-document visibility, remote AI, silent correction |
| **Document Application** | Save orchestration, document lifecycle use cases, title update, viewer read model | Document-level commands and read results | Camera/OCR SDK details, provider URIs, raw keys |
| **Library & Search** | Newest-first library query, normalized title/content lookup, snippets, page relevance | Library and search results | Authoritative document writes, semantic inference, analytics |
| **Trash & Erasure** | Trash transitions, purge eligibility, restore, permanent delete, Erase All orchestration | Lifecycle outcomes and counts | Forensic-erasure claims, deletion of external exports/backups |
| **PDF Export** | Searchable PDF composition, progress, cancellation, temporary-output lifecycle | A user-directed export operation | Broad file access, remote upload claims, collection backup |
| **Encrypted Backup & Restore** | Archive snapshot, versioned format, passphrase-derived archive protection, validation, staging, replace-only restore, backup freshness | Create/update/restore operations and non-sensitive status | Automatic scheduling, provider accounts, cloud semantics, sync, passphrase persistence |
| **Vault** | Authoritative encrypted structured records, encrypted assets, drafts, operation journals, migrations, integrity checks | Transactional repositories and encrypted streams | UI state, camera/OCR logic, external destinations |
| **Search Index** | Local normalized index and index rebuild | Exact/partial query capability with page mapping | Authority over document text, remote or semantic search |
| **Device Security** | Keystore-backed key protection, cryptographic services, secret lifetime, secure randomness | Opaque encryption/decryption and key-gating capabilities | UI policy, raw key distribution, proprietary cryptography |
| **Android Platform Gateway** | Camera/permission bridge, system authentication, Create/Open Document, Sharesheet, browser, lifecycle and device signals | Narrow platform capabilities | Domain decisions, content analytics, provider-specific business logic |
| **Diagnostics & Policy Guardrails** | Stable non-content error codes, local release-safe technical logging, build/manifest/dependency checks | Sanitized diagnostics and release evidence | User content, remote telemetry, behavior profiling |
| **Localization & Accessibility Support** | English/Hindi resource completeness rules, semantic labels, formatting and locale services | Locale-safe text and accessibility semantics | Feature decisions or user-content translation |

### Cross-cutting ownership rules

- The Vault is the only module allowed to persist authoritative document content.
- The Search Index may persist only derived searchable forms and page mappings. It never mutates source text.
- Device Security is the only module allowed to handle unwrapped local keys or passphrase-derived archive keys.
- Android Platform Gateway is the only module allowed to invoke privileged Android capabilities or hold system URI grants.
- Diagnostics receives sanitized codes and coarse context only. Feature modules must remove content before reporting.
- Accessibility and localization are requirements of every presentation surface, not alternate implementations.

## 5. Dependency Rules

### 5.1 Direction

Dependencies point inward:

1. **Presentation** depends on application contracts and presentation models.
2. **Application workflows** depend on domain rules and capability ports.
3. **Domain** depends on nothing outside the domain language and standard value semantics.
4. **Adapters** depend on the inward-facing ports they implement.
5. **App composition** may see concrete implementations solely to connect them; features may not use composition as a service locator.

No inward layer may import or name an outward implementation.

### 5.2 Prohibited dependencies

- UI must not read or write the database, filesystem, Keystore, camera, OCR engine, or system provider directly.
- Feature modules must not call another feature's storage or implementation internals.
- Domain rules must not depend on Android types, UI state, clock globals, filesystem paths, database records, OCR SDK types, or cryptographic libraries.
- Search must not become a second source of truth.
- Backup must not serialize live database files, local encryption keys, provider identities, caches, or implementation-specific index files.
- Export and backup must not share a misleading generic “upload” abstraction; they have different product promises and security rules.
- OCR must not write directly to saved documents or indexes.
- Scanner and image processing dependencies must not receive reviewed text, titles, or unrelated document history.
- No dependency may add a network permission, hidden runtime model download, telemetry endpoint, or undeclared content collection.
- Cyclic module dependencies are forbidden.

### 5.3 Inter-module communication

- Synchronous user decisions cross boundaries as explicit application requests and results.
- Long operations expose progress, cancellation, and terminal outcome through application-owned workflow state.
- Durable cross-module effects use repository transactions and operation journals, not an in-process event bus with untraceable side effects.
- Identifiers and immutable value records cross boundaries; mutable database entities, raw file handles, SDK objects, and raw encryption keys do not.
- Time, locale, storage capacity, authentication, and randomness enter through explicit ports so behavior can be tested deterministically.

### 5.4 Enforcement

Architecture rules are enforced by build-time module visibility, dependency graph checks, merged-manifest checks, static analysis, dependency inventory, and review ownership. A review convention alone is insufficient for the no-network and secret-boundary guarantees.

## 6. Feature Boundaries

Feature boundaries describe complete user outcomes. They coordinate modules through application workflows but do not create alternate data stores.

| Feature boundary | Begins | Completes | Authoritative result | Explicit exclusions |
|---|---|---|---|---|
| **First Run & Trust** | Fresh installation | Language, Local Only or backup setup outcome, and lock choice are recorded | Minimal non-content settings | Account, age collection, marketing carousel, repeated backup pressure |
| **Document Digitization** | User taps Scan | A valid saved document becomes visible and searchable | Ordered page images, final reviewed text, approved title | Gallery/PDF import, handwriting promise, post-save page/text editing, new AI |
| **Retrieval & Reading** | User opens Library or types a query | Correct document and relevant page are displayed | Read-only document view derived from Vault | Folders, tags, custom sort, semantic search |
| **Portable Copy** | User selects Export | Local searchable PDF is generated and handed to a selected system destination | External user-owned PDF copy | Batch export, image/text formats, upload verification |
| **Local Lifecycle Control** | User deletes, restores, purges, or erases | Local lifecycle transition is transactionally complete | Active/trashed/deleted local state | External-copy deletion, forensic-erasure claim, custom retention |
| **Private Access** | App enters a protected state | Device authentication grants a time-bounded foreground session | Session authorization only | Patram password, identity account, remote recovery |
| **Encrypted Continuity** | User explicitly starts backup or restore | Archive handoff succeeds locally, or validated staged content replaces the collection | External encrypted archive or restored local collection | Automatic backup, sync, merge restore, Patram cloud, provider-account logic |

The Digitization feature is one controlled state machine:

```mermaid
stateDiagram-v2
    [*] --> Capturing
    Capturing --> PageReview
    PageReview --> OCRProcessing: Pages approved
    OCRProcessing --> TextReview: OCR results or visible failures
    TextReview --> TitleReview: Text review accepted
    TitleReview --> Committing: Save
    Committing --> Saved: Atomic commit succeeds
    Committing --> TitleReview: Recoverable failure
    OCRProcessing --> PageReview: Cancel OCR
    Capturing --> Discarded: Confirm discard
    PageReview --> Discarded: Confirm discard
    TextReview --> Discarded: Confirm discard
    TitleReview --> Discarded: Confirm discard
    Discarded --> [*]
    Saved --> [*]
```

OCR completion alone never advances a draft past Text Review. Low-confidence and failed pages remain marked until the user makes an informed review decision. Only the Committing-to-Saved transition creates Library and search visibility.

## 7. Layer Responsibilities

### 7.1 Presentation layer

The presentation layer renders the nine PRD screens, exposes current state, accepts user intent, announces progress and errors accessibly, and launches Android system surfaces through application requests. It owns transient visual state only.

It must:

- render domain meaning in clear English or Hindi;
- respect system navigation, back behavior, text scaling, TalkBack, contrast, reduced motion, and focus order;
- distinguish pending, successful, failed, partial, locked, and stale-backup states;
- avoid showing document content before access authorization; and
- never infer business completion from an SDK callback without application validation.

It must not make persistence, security, OCR-acceptance, deletion, or backup-validity decisions.

### 7.2 Application layer

The application layer owns use-case coordination and durable workflow state. It is the only layer that may sequence multiple domain and capability operations into a user outcome.

It owns:

- the capture-to-save state machine;
- save, title-update, trash, restore, purge, export, backup, restore-backup, lock, and Erase All workflows;
- progress and cancellation semantics;
- transaction and staging boundaries;
- policy checks such as page limit, review completion, available capacity, session authorization, and backup freshness; and
- mapping infrastructure failures into stable product outcomes.

### 7.3 Domain layer

The domain layer expresses product truth without platform knowledge. Its concepts include Document, Page, Draft, Reviewed Text, Title, Document Lifecycle, Backup Strategy, Backup Freshness, Collection Revision, Retention Deadline, and Operation Outcome.

It owns invariants such as:

- page count is 1–25 for a saved document;
- every page retains an image and a text-review state, including explicit empty text;
- a suggested title cannot be approved before Text Review;
- only final reviewed text and the approved title are indexable;
- active, trashed, and permanently deleted states are mutually exclusive;
- restore is replacement, not merge;
- Local Only remains valid when backup setup is cancelled; and
- a collection mutation makes the previous backup stale.

### 7.4 Capability ports

Ports state what the application needs: capture a page, prepare an image, recognize printed text, transact with the vault, query the index, authenticate the user, protect a stream, generate a PDF, open a system destination, inspect available capacity, or obtain a trustworthy clock.

Ports use Patram-owned data shapes and failure categories. They do not expose vendor-specific objects. A port must be as narrow as its current MVP use; it must not become a general platform wrapper.

### 7.5 Infrastructure and platform adapters

Adapters implement ports using Android and vetted local libraries. They own format conversion, SDK lifecycle, platform permission behavior, cryptographic provider calls, transactional persistence mechanics, and system-surface integration.

An adapter must:

- validate untrusted external input before returning it inward;
- remove content from exceptions and diagnostics;
- honor cancellation and resource bounds;
- declare its permissions and data access; and
- be replaceable without changing domain rules or user promises.

## 8. Data Flow

### 8.1 Primary scan-to-save flow

```mermaid
flowchart LR
    U["User capture intent"] --> C["Capture Workflow"]
    C --> DS["Encrypted Draft Store"]
    C --> PP["Page Preparation"]
    PP --> DS
    PP --> OCR["On-device OCR"]
    OCR --> TR["Text Review"]
    TR --> DS
    TR --> TS["Deterministic title suggestion"]
    TS --> TC["Title confirmation"]
    TC --> COMMIT["Document commit coordinator"]
    COMMIT --> V["Encrypted authoritative Vault"]
    COMMIT --> IDX["Encrypted local Search Index"]
    V --> LIB["Library / Viewer"]
    IDX --> LIB
```

1. Capture writes each accepted raw page into encrypted draft staging and records order plus review metadata.
2. Page Preparation creates the user-approved crop, orientation, and Original/Enhanced representation. Raw capture material not required for the reviewed draft is retired promptly.
3. OCR reads one prepared page at a time through a decrypted stream or bounded memory buffer and returns recognized text, page association, status, and available confidence signals.
4. Text Review persists user edits at safe checkpoints in the encrypted draft. Empty reviewed text is a valid, explicit value; missing review state is not.
5. The title suggestion uses only final reviewed text or local date/time. It is deterministic, labeled, and editable.
6. The commit coordinator validates the complete draft, stages permanent encrypted assets, writes integrity metadata, and atomically publishes the document and index entries.
7. The document appears in Library and search only after the authoritative commit succeeds.

### 8.2 Search and view flow

1. Query text remains in memory and is normalized locally using versioned Unicode rules.
2. The Search Index evaluates approved titles and final reviewed page text only.
3. It returns document identifier, relevant page identifier, and minimal snippet data.
4. Library resolves current active-document metadata from the Vault; stale or trashed index hits are discarded defensively.
5. Viewer requests only the selected document and current page. Full-resolution neighboring pages are loaded lazily and bounded.
6. Query text and snippets are never logged or persisted as history.

### 8.3 Export flow

1. The user selects Export for one saved document in an authorized session.
2. Export reads page imagery and final reviewed text as streams from the Vault.
3. PDF composition writes to an app-controlled temporary output with page order, image authority, and reviewed searchable text preserved.
4. The completed file is validated locally before Android receives a temporary, narrowly scoped grant or system-destination stream.
5. Patram reports local generation and handoff state only. It does not claim that a remote destination uploaded or retained the file.
6. Cancellation or failure leaves the source document unchanged and schedules immediate cleanup of temporary output.

### 8.4 Collection-mutation flow

Every successful save, title update, trash move, restore, permanent delete, or Erase All advances a monotonically increasing local collection revision. Backup freshness compares the revision captured by the last successful archive with the current revision; no document inspection or provider polling is required.

## 9. Error Flow

### 9.1 Error categories

Infrastructure failures are translated at their boundary into one of the following product-level categories:

| Category | Examples | Required system behavior |
|---|---|---|
| **User-decision required** | Camera denied, authentication cancelled, destination cancelled, discard confirmation | Preserve state; explain consequence and available action without pressure |
| **Correctable input** | Blur warning, invalid crop, short/mismatched passphrase, no pages, invalid export destination name | Keep the user at the relevant step; preserve valid work |
| **Transient capability** | Camera unavailable, OCR engine interruption, temporary provider failure | Offer bounded retry or return to the last safe state |
| **Resource limit** | Low storage, low memory, thermal constraint, maximum page count | Stop before unsafe work, preserve draft, state the minimum recovery action |
| **Unsupported or incompatible data** | Unsupported backup version, malformed archive, unsupported content | Reject without mutation; do not guess or partially import |
| **Integrity or authentication failure** | Wrong backup passphrase, tampered archive, failed content authentication, corrupt staged asset | Fail closed; preserve current collection; reveal no sensitive detail |
| **Internal defect** | Broken invariant, migration failure, unexpected dependency failure | Contain the operation, retain prior valid data, provide a stable support code |

### 9.2 Error propagation

```mermaid
flowchart LR
    F["Platform / library failure"] --> A["Adapter sanitizes and categorizes"]
    A --> W["Application workflow decides rollback, retry, or preservation"]
    W --> J["Draft or operation journal records safe state"]
    W --> U["Presentation explains consequence and next action"]
    W --> D["Local diagnostic code only"]
```

Raw exceptions, filesystem paths, OCR content, titles, filenames, queries, passphrases, provider identities, page images, and cryptographic material never cross into user-visible diagnostics or release logs.

### 9.3 Recovery rules

- **Capture/OCR/Text Review:** retain the encrypted draft at the latest safe checkpoint. A retry resumes the affected page or phase, not the entire document when avoidable.
- **Save:** keep the draft until the permanent document and index commit are validated. Startup recovery completes or rolls back an interrupted commit deterministically.
- **Search-index failure:** retain the document, mark the derived index for rebuild, and never delete source records to repair search.
- **Export:** delete incomplete temporary output where the platform permits; never mutate the source.
- **Backup:** never overwrite an existing archive unless its passphrase is authenticated and the destination can provide a safe replacement path. On failure, retain the previous valid archive where the provider permits.
- **Restore:** current data remains untouched until the entire archive is authenticated, validated, capacity-checked, staged, and explicitly confirmed.
- **Migration:** a failed migration must not open partially migrated data as normal. The prior valid store remains recoverable or the application enters a bounded recovery state.
- **Deletion:** interrupted purge resumes from a journaled lifecycle state; it must not resurrect an item into normal search or present a deleted shell as readable.

## 10. Storage Flow

### 10.1 Storage zones

| Zone | Contents | Lifetime | Protection |
|---|---|---|---|
| **Authoritative Vault** | Document metadata, ordered page records, reviewed text, title, lifecycle state, integrity metadata | Until permanent delete or Erase All | App-private, encrypted, transactionally managed |
| **Encrypted Asset Store** | Saved page images and thumbnails | Document lifetime | Independently encrypted assets with authenticated integrity |
| **Encrypted Draft Store** | Captures, page corrections, OCR results, text edits, title state, workflow checkpoint | Until save or confirmed discard | App-private, encrypted, excluded from search |
| **Derived Search Store** | Normalized title/page text index and page mapping | Rebuildable | App-private and encrypted at rest |
| **Operation Journal** | Non-content commit, migration, purge, export-cleanup, backup, and restore checkpoints | Until reconciliation | App-private; identifiers and states only where possible |
| **Ephemeral Work Area** | Bounded decrypted buffers and unavoidable temporary products | Active operation only | Memory preferred; app-private temporary storage only when unavoidable; prompt cleanup |
| **Minimal Preferences** | Language, app-lock mode, backup strategy/status, retained URI grant, disclosure flags, non-sensitive version state | Until settings change or Erase All | App-private; sensitive values encrypted; no passphrase |
| **External User Space** | Exported PDFs and encrypted backup archives | Controlled by user and destination provider | PDFs are outside Patram's protection; backup archives retain cryptographic protection but provider custody is outside Patram |

Android automatic backup excludes every Patram-owned zone containing document content, derivatives, keys, grants, drafts, or sensitive settings.

### 10.2 Logical data model

The architecture recognizes these logical records without prescribing database tables:

- **Document:** stable identifier, approved title, creation/update time, page count, active/trashed lifecycle, retention deadline, and integrity state.
- **Page:** stable identifier, document association, approved order, saved image reference, final reviewed text, and OCR-review outcome.
- **Draft:** current workflow phase, ordered draft pages, review transforms, recognition state, reviewed text checkpoints, title state, and last safe update.
- **Asset:** encrypted payload reference, media characteristics needed for rendering, authenticated integrity value, and lifecycle owner.
- **Collection State:** schema version, collection revision, migration state, and recovery markers.
- **Backup State:** Local Only or Encrypted Backup, selected destination grant when retained, last successful archive revision/time, and computed freshness state.

Provider account names, recovery passphrases, raw local keys, search history, usage profiles, and analytics identifiers are not part of the model.

### 10.3 Local encryption model

- Patram uses envelope encryption: randomly generated data-encryption keys protect structured content and asset streams; Android Keystore-protected key material wraps those data keys.
- Authenticated encryption is required so modified ciphertext is detected before use.
- Raw keys are never exposed outside Device Security. Repository consumers receive decrypted bounded streams or domain records only after authorization.
- When app lock is enabled, access to vault key material is gated by Android biometric or device credential authentication and a foreground session no longer than the PRD one-minute threshold. Screen lock closes the session immediately.
- Enabling or disabling app lock changes key wrapping transactionally after successful device authentication; it does not decrypt and rewrite every document.
- Local vault keys and backup passphrase-derived keys are independent. Compromise or loss of one does not silently unlock the other.
- Erase All first makes local encrypted content inaccessible by destroying Patram-held key references, then removes records and assets. Patram does not claim forensic erasure from flash storage.

### 10.4 Atomic document commit

1. Validate page count, ordered prepared assets, explicit text-review state for every page, title-step completion, available capacity, and active authorization.
2. Write permanent encrypted assets into a staging location and verify their authenticated integrity.
3. Record a non-visible commit manifest linking the draft, final assets, page text, title, and intended collection revision.
4. Move the complete staged asset set into its final app-private location using the strongest atomic filesystem operation available.
5. In one structured-store transaction, insert the authoritative document, pages, reviewed text, lifecycle metadata, and search entries; advance the collection revision; then mark the document visible.
6. Retire the draft only after the committed document can be reopened and its index mapping is valid.
7. On startup, reconcile any commit manifest: complete a provably valid commit or remove orphaned staged data while retaining the draft.

### 10.5 Updates, Trash, and deletion

- Title edits update the authoritative title and derived title index in one transaction and advance the collection revision.
- Moving to Trash changes lifecycle state, removes normal search visibility, sets the retention deadline, and advances the revision in one transaction; content assets remain encrypted in place.
- Restore reverses that state and restores index visibility transactionally.
- Permanent deletion first makes the record unavailable to normal reads, then deletes indexes, thumbnails, reviewed text, page assets, and references under an operation journal. Completion removes the final tombstone.
- Trash expiry is evaluated on suitable app execution. No timer wakes the device solely for purge.
- Erase All invalidates local key access, clears all Patram-owned zones and grants, and returns to first-run state. External exports and backup archives are never touched.

### 10.6 Schema and format evolution

The local schema, encrypted-asset format, search normalization rules, and backup archive format are independently versioned. Migrations are forward-only for installed app updates, transactional or staged, idempotent after interruption, and tested against every previously released version. No migration may silently discard a document because a derivative index or thumbnail is incompatible; derivatives are rebuilt instead.

## 11. OCR Flow

### 11.1 OCR boundary

OCR is a replaceable on-device capability behind a narrow recognition port. The selected engine and Latin/Devanagari models ship with the installable application or Play-delivered install artifact and require no first-use download. The adapter has no network capability and receives one prepared page at a time.

OCR returns:

- page identifier;
- recognized Unicode text with line structure where available;
- success, partial, failed, or cancelled status;
- bounded confidence or quality signals when the engine can provide meaningful values; and
- non-content technical diagnostics suitable for error mapping.

It does not return an instruction to save, index, classify, correct, translate, or rewrite the document.

### 11.2 OCR sequence

1. Page Review locks the approved page order and visual treatment for the current OCR attempt.
2. The workflow checks available storage, memory headroom, cancellation state, and model availability.
3. Each prepared page is decoded to a bounded working representation. Full-document decoding is prohibited.
4. The OCR adapter recognizes Latin and Devanagari locally and emits progress by current page and completed page count.
5. Each result is persisted to the encrypted draft with its page association before the next safe checkpoint.
6. Failure produces explicit empty editable text labeled as not recognized; no fabricated placeholder enters reviewed text.
7. Text Review displays image and recognized text together. The user may edit, retry the affected page, enter text manually, or knowingly accept the visible result.
8. An Accept All action may mark ordinary pages reviewed, but failed and low-confidence pages remain visibly identified at the decision point.
9. The final page-level reviewed text—not raw OCR output—is handed to title suggestion, save, search, and export.

### 11.3 Title suggestion

Title suggestion is a small deterministic rule within the OCR/Text Review boundary, not a general AI system. It selects a suitable first meaningful line from final reviewed text or falls back to `Document — [local date and time]`. It performs no network call, classification, semantic inference, or hidden correction. The user-visible title is not authoritative until approved or replaced.

### 11.4 OCR performance and integrity

- Concurrency is bounded by measured memory and thermal behavior on BD-1, not by the number of device cores alone.
- Working images are released between pages; only small previews and the active editable text remain in presentation memory.
- Cancellation is checked between expensive stages and acknowledged within the PRD budget.
- Unicode is preserved end to end. Search normalization is applied to a derived index and never rewrites reviewed text.
- OCR engine upgrades are benchmarked against the locked corpora before adoption. A higher average score cannot hide regression below the per-device Latin, Devanagari, or mixed-script thresholds.
- Raw OCR output may be retained only inside the active encrypted draft when needed for Retry or review comparison; the saved document retains the final reviewed text.

## 12. Scanner Flow

### 12.1 Capture boundary

The scanner is a user-driven capture pipeline, not a background camera service. It interacts with the camera only after the user chooses Scan and after any required contextual permission. It has no gallery access and no broad media permission.

### 12.2 Capture sequence

1. **Start:** Capture Workflow creates an encrypted draft identifier and requests the narrow camera capability.
2. **Guide:** The adapter provides page-boundary guidance and available flash control without treating automatic detection as fact.
3. **Capture:** Shutter acknowledgement is immediate. The captured frame enters app-private encrypted staging; it never enters the public photo gallery.
4. **Assess:** Page Preparation estimates boundary, orientation, blur, brightness, darkness, and completeness. These are warnings, not automatic rejection.
5. **Review:** The user can crop, rotate, reorder, retake, remove, add a page, and choose Original or Enhanced for readability.
6. **Prepare:** The selected crop, rotation, and treatment produce a normalized saved-page candidate. Enhancement may improve readability but must not invent, remove, or rewrite visible content.
7. **Checkpoint:** Approved page order and transforms are persisted in the encrypted draft.
8. **Continue:** With 1–25 pages and explicit image review complete, the workflow hands prepared pages to on-device OCR.
9. **Cancel:** Confirmed discard removes staged captures, derivatives, and draft references. Unconfirmed navigation preserves the draft.

### 12.3 Image representation policy

- The prepared saved-page image is the visual authority for view and export.
- A small encrypted thumbnail is a derivative for Library use and can be rebuilt.
- Full-resolution images are decoded on demand and never all retained in memory.
- Image compression must meet the median storage budget without making ordinary zoom unreadable or damaging OCR utility.
- Original and Enhanced are the only v1 render treatments. The architecture does not expose a general filter plug-in system.
- Retaken, removed, and cancelled page assets become eligible for prompt secure-reference removal and cleanup.

### 12.4 Interruption behavior

Rotation, brief backgrounding, and process recreation restore the latest encrypted capture or review checkpoint when Android permits. Camera hardware state itself is reacquired rather than serialized. If the device revokes permission or camera access, already staged pages remain available for review or explicit discard.

## 13. Security Boundaries

### 13.1 Trust zones

```mermaid
flowchart TB
    USER["User and device authentication"]
    UI["Patram presentation session"]
    CORE["Patram domain and application core"]
    VAULT["Encrypted app-private Vault"]
    PLATFORM["Android trusted capabilities"]
    EXT["User-selected external destination"]
    DEP["Vetted third-party local libraries"]

    USER -->|"explicit intent / authentication"| UI
    UI -->|"authorized requests"| CORE
    CORE -->|"opaque protected access"| VAULT
    CORE -->|"narrow ports"| PLATFORM
    CORE -->|"least data required"| DEP
    PLATFORM -->|"system-mediated handoff"| EXT
```

There is deliberately no Patram server trust zone.

### 13.2 Data classification

| Classification | Examples | Architectural treatment |
|---|---|---|
| **Restricted content** | Page images, reviewed text, OCR output, titles, thumbnails, snippets, PDFs before handoff | Encrypted at rest; authorized, bounded access; never logged or transmitted by Patram |
| **Secrets** | Local data keys, Keystore wrapping material, backup passphrase and derived keys | Device Security only; opaque handles; shortest practical memory lifetime; never persisted in recoverable plaintext |
| **Sensitive metadata** | Document counts, dates, Trash state, backup time/status, retained URI grant | Minimized; app-private; excluded from analytics and Android backup |
| **Operational non-content** | App/schema version, stable error code, coarse device condition, benchmark result | May be logged locally if it cannot identify content or behavior; no remote telemetry in v1 |

### 13.3 Authentication boundary

- Access control begins before Library data is requested, not after sensitive data has been rendered.
- With app lock enabled, device authentication opens a foreground vault session for at most one minute after backgrounding; screen lock invalidates it immediately.
- Authentication cancellation or failure returns only Locked State. The UI receives no titles, thumbnails, snippets, last-viewed page, or document counts.
- Device authentication establishes local access, not identity. Patram stores no biometric, credential, password, or recovery factor.
- Export, backup, restore, settings changes affecting protection, and Erase All cannot bypass a locked session.

### 13.4 Local cryptographic boundary

- Only standards-based, reviewed cryptography from maintained implementations is allowed; custom ciphers or ad hoc key derivation are prohibited.
- Local content uses authenticated envelope encryption with Android Keystore-protected wrapping material and cryptographically secure random keys/nonces.
- Associated data binds ciphertext to its expected record type, identifier, format version, and ownership context so encrypted assets cannot be silently substituted.
- Decryption occurs only after authorization and integrity verification. Authentication failure is a data-integrity event, not an empty document.
- Key identifiers and format versions may be persisted; raw unwrapped keys may not.

### 13.5 Encrypted backup boundary

The backup archive is portable and cryptographically independent of the device vault.

- The archive uses a public, versioned construction: **Argon2id** for memory-hard passphrase derivation, **HKDF-SHA-256** for purpose-separated archive keys, and **AES-256-GCM** authenticated encryption for bounded records with unique nonce material.
- Exact Argon2id cost parameters are versioned in the archive header, must meet a security-reviewed minimum, and are calibrated on BD-1 so backup and restore remain within PRD budgets. Lowering parameters requires a security decision, not a performance shortcut.
- The non-secret header contains only format identification, version, KDF parameters, salt, and information needed to attempt compatible restoration. Document names, counts, types, dates, and provider details remain encrypted.
- The encrypted manifest binds collection revision, ordered records, sizes, hashes, archive completeness, and format versions. Record identifiers and sequence are authenticated to prevent substitution, reordering, duplication, or silent truncation.
- Passphrase encoding and Unicode normalization rules are part of the archive version so later compatible releases derive the same key.
- The recovery passphrase and derived keys exist only for the active operation and are cleared to the extent the runtime permits. They are never stored, logged, transmitted, or used as local vault keys.
- Updating a retained destination first authenticates the existing archive with the entered passphrase. A wrong passphrase can never authorize overwrite.
- If a provider cannot offer a safe replacement path, Patram requires a new system Create Document destination rather than risking the previous valid archive.

### 13.6 Restore boundary

An archive selected through Open Document is untrusted input even when the user created it previously.

Restore must:

1. impose strict limits before allocation on header size, record count, record size, declared total size, page count, and supported format version;
2. reject path traversal, executable content, unexpected record types, duplicate identifiers, integer overflow, decompression abuse, malformed Unicode, and unsupported future versions;
3. derive keys and authenticate the archive before treating any metadata as true;
4. decrypt into an isolated encrypted staging vault, never over the live collection;
5. validate every record, document invariant, page count, asset hash, collection manifest, and capacity requirement;
6. rebuild the native Search Index from archived approved titles and final reviewed text rather than trusting serialized engine-specific index files;
7. request explicit replace confirmation only after validation succeeds; and
8. atomically swap the staged collection into use, with deterministic startup recovery if interrupted.

The archive contains the logical indexing records and version information required for rebuild, not a privileged copy of local implementation-specific index storage.

### 13.7 External destination boundary

- Exported PDFs leave Patram's protection after system handoff.
- Encrypted archives remain protected by their passphrase, but destination availability, transfer, retention, account security, and deletion are outside Patram's control.
- URI grants are narrow, purpose-specific, and retained only when needed to update the user-selected backup archive.
- Malicious or faulty destination providers are assumed possible. Provider display names, success claims, and remote state are not trusted as proof of durable transfer.

### 13.8 Process, display, and diagnostic boundary

- Recent-app previews are obscured before document content can be captured.
- Notifications contain no document title, thumbnail, snippet, filename, or progress detail that reveals content. v1 should avoid notifications because heavy work is user-attended.
- Clipboard use is absent.
- Plaintext is not written to shared storage or ordinary logs.
- Crash and support diagnostics contain stable non-content codes and coarse technical context only.
- Production builds disable debug surfaces, test keys, verbose SDK logging, and content inspection hooks.

### 13.9 Supply-chain and release boundary

Every dependency is treated as code executing with Patram's process privileges. Release controls must verify:

- dependency source, version pin, maintainer health, license, known vulnerabilities, data behavior, model provenance, and replacement owner;
- no dependency manifest contributes `INTERNET`, broad media, all-files, advertising, or unrelated permissions;
- OCR and scanner behavior remains functional offline and does not attempt model or configuration downloads;
- the final merged manifest and signed release perform zero Patram-process network connections;
- Android automatic backup exclusions cover every sensitive path; and
- the release candidate passes threat review, archive adversarial tests, migration tests, locked-corpus benchmarks, accessibility review, and Play policy checks.

## 14. Future Extension Points

An extension point is a boundary that keeps a current responsibility replaceable. It is not authorization to build the future capability now. No placeholder screen, remote service, schema payload, permission, dependency, feature flag, or background worker may ship solely for these possibilities.

### 14.1 Additional document sources

Capture Workflow consumes reviewed page inputs through a source-neutral page-ingress contract. After MVP evidence, Android Photo Picker or system PDF import may implement that contract. v1 includes only camera capture and therefore requests no gallery or broad storage access.

### 14.2 Additional OCR engines, scripts, and reprocessing

The OCR recognition port isolates vendor output from Patram's page-level recognition result. A later engine, script pack, or explicit post-save reprocessing workflow may be added without allowing OCR to bypass Text Review. Models must remain privacy-compatible, benchmarked, size-conscious, and available under the product's declared offline behavior.

### 14.3 Post-save text or page correction

The authoritative model uses stable document and page identifiers, which permits a future revision workflow. v1 does not expose such mutations. If added, revisions must update reviewed text, index, export, backup freshness, and recovery atomically; the original page image remains authoritative.

### 14.4 Retrieval at larger proven scale

Library queries use a Search capability rather than embedding index-engine behavior in screens. If real collections outgrow the 100-document / 500-page benchmark, the index implementation may change or later organization concepts may be added without changing authoritative storage. No folders, tags, vector store, semantic model, or 1,000-document optimization ships in v1.

### 14.5 Archive evolution

The backup format uses versioned headers, records, cryptographic parameters, and explicit compatibility rules. Later releases may add record types or stronger parameters through additive versions while retaining safe read compatibility where promised. Unknown future versions fail without altering local data. The format seam does not imply automatic backup or sync.

### 14.6 Optional encrypted continuity

A future end-to-end encrypted continuity product, if evidence and a separate architecture justify it, must enter through a new explicit boundary outside the local Vault. It may not turn the current repository into a remote repository, reuse local vault keys as server credentials, weaken Local Only, or make export/account recovery dependent on a service. No account, network client, sync log, conflict engine, or server schema exists in v1.

### 14.7 Additional platforms

Domain rules and application workflows avoid UI-toolkit and Android storage types, while Android behavior remains behind capability ports. This keeps future platform evaluation possible without compromising the native Android MVP. Patram does not build a cross-platform abstraction layer before another platform is approved.

### 14.8 Monetization

v1 has no entitlement or billing module. If monetization is later approved, it must be a separate product boundary and may not gate access to existing documents, permanent deletion, truthful storage information, or reasonable export. No speculative billing dependency belongs in the MVP.

### 14.9 Advanced intelligence

Future summaries, extraction, semantic retrieval, or document questions require a new architecture and product review under the Constitution and AI Principles. They must not be smuggled through the OCR boundary. The v1 domain preserves source images, reviewed text, page identity, and explicit machine-output status—the minimum provenance needed to assess such a future safely—but contains no generative model, vector index, remote inference port, or training pipeline.

## Architecture Fitness Tests

The architecture remains valid only while these statements are continuously provable:

1. A signed Play build has no `INTERNET`, broad media, or all-files permission and initiates no network connection.
2. First launch through scan, OCR, Text Review, title approval, save, search, view, PDF generation, Trash, and local-destination backup/restore works in airplane mode.
3. Unreviewed OCR cannot become saved, indexed, or exported as reviewed text.
4. Process death at every workflow checkpoint yields a recoverable draft, the previous valid collection, or a complete committed result.
5. Wrong-passphrase, tampered, truncated, oversized, malformed, or future-version archives cannot change the current collection.
6. Search-index and thumbnail deletion can be repaired from authoritative data without document loss.
7. No content or secret reaches logs, diagnostics, recent-app previews, notifications, analytics, Android automatic backup, or unintended system storage.
8. All NFR-04 and NFR-06 budgets pass on the fixed benchmark devices and corpora with bounded memory and prompt cancellation.
9. English and Hindi core/error flows remain complete, accessible, and Unicode-safe under TalkBack and 200% font scaling.
10. A dependency can be replaced at its adapter boundary without changing domain rules or weakening Patram's public promise.

## Closing Architecture Standard

Patram v1 should feel simple because complexity is contained behind honest boundaries. The architecture keeps the user's pages authoritative, machine output reviewable, storage local and protected, failures survivable, external movement deliberate, and future ambition subordinate to present trust.

**Patram is a quiet page with a strong spine. This architecture is that spine made enforceable.**
