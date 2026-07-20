# Product Requirements Document — Patram (पत्रम्)

**Version:** 1.1  
**Date:** 17 July 2026  
**Status:** MVP definition for Google Play launch  
**Product:** Android mobile application  
**Authority:** [Product Constitution v1.1](./PRODUCT_CONSTITUTION.md) and [Product Principles v1.0](./PRODUCT_PRINCIPLES.md), both immutable for this PRD

## Document Purpose

This PRD defines the smallest complete version of Patram that can honestly deliver its founding promise on Google Play:

> **Patram helps people transform any physical document into an intelligent, searchable, secure digital document they fully control.**

The MVP is intentionally narrow. It must complete one loop exceptionally well:

> **Scan → OCR → review and edit text → approve a suggested title → save privately → find again → export, back up, or delete.**

If a proposed capability does not make that loop possible, trustworthy, or launchable, it does not belong in v1.

## Founding Scope Decisions

These decisions prevent the MVP from becoming an unfocused document platform:

- **Android only.** The public launch target is Google Play.
- **Individuals, not organizations.** Patram v1 serves personal document collections, not teams or regulated enterprise workflows.
- **Local-first and account-free.** Local Only is the default. v1 has no Patram account, server storage, cloud sync, or Patram-initiated document upload. A user may instead enable a user-controlled encrypted backup archive written through Android's system document provider; Patram itself never authenticates to or connects directly with a backup service.
- **Printed documents first.** v1 recognizes printed Latin and Devanagari scripts. Handwriting recognition is not promised.
- **Common documents, not literal universality.** “Any physical document” describes the range of paper types Patram aims to accept. It does not promise perfect recognition, legal equivalence, archival reproduction, or unlimited page counts.
- **Useful intelligence, not generative AI.** v1 intelligence is on-device OCR, user-reviewed and editable recognized text, content indexing, search, and a transparent, editable title suggestion. Summaries, chat, semantic search, and automatic classification are excluded.
- **Free launch, no ads.** v1 contains no payment flow, subscription, advertising, or data monetization. This validates the core value before monetization adds pressure or scope. It is not a promise that every future capability will be free.

## Release Definition

Patram v1 is launchable only when a person can, without creating an account or relying on a network connection:

1. scan and correct the page images of a 1–25 page printed document;
2. run OCR on-device before saving;
3. review and edit the recognized text page by page;
4. approve or replace a title suggested from the reviewed text;
5. save it as an encrypted, locally stored document;
6. search for it using its title or reviewed text;
7. open the correct page;
8. export it as a searchable PDF through an Android system destination;
9. optionally create and restore a user-controlled encrypted backup archive;
10. restore it after an accidental deletion or remove it permanently; and
11. protect access with the device's authentication mechanism.

Failure of any of these outcomes breaks the MVP promise.

---

## 1. Product Overview

Patram v1 is a private document scanner and retrieval application for Android. It converts photographs of common paper documents into clean digital pages, extracts printed text on the device, lets the user review and correct that text, indexes the approved text for fast retrieval, and stores the resulting document inside protected app storage.

The product is deliberately not a general file manager. Its value is not merely producing a PDF; phone cameras and many existing apps already do that. Patram's value is the complete relationship among capture quality, offline text recognition, retrieval, security, and user ownership.

### Core user promise

“I can turn this paper into a document I can find later, while choosing whether it remains only on my device or is copied into an encrypted backup I control.”

### What “intelligent” means in v1

- Patram recognizes supported printed text on-device.
- Patram shows recognized text page by page and requires an opportunity to review and edit it before save.
- Patram makes the user-approved text searchable.
- Patram suggests a title from the reviewed text or the scan date.
- Patram indicates that recognized text and suggested titles are machine-produced and may be wrong.
- The user can replace the suggested title before save.

No other AI claim belongs in v1.

### Initial market assumption

The initial market is Android users in India. The interface launches in English and Hindi. OCR supports printed Latin and Devanagari scripts. This scope should be validated during closed testing; Patram must support fewer languages well rather than claim poor support broadly.

### Age scope

Patram v1 is intended for people aged 13 and above. The Google Play target-age selections are **13–15, 16–17, and 18+**. Patram is not designed for children under 13 and must not use child-directed imagery, wording, or promotion. Because the declared audience includes teenagers, the app, privacy policy, SDK choices, support material, and store listing must remain appropriate for that audience and satisfy any applicable Google Play Families obligations. v1 does not collect date of birth or add an age-verification flow.

### Store positioning boundary

The Play Store listing must use language such as “scan common printed paper documents” and name supported scripts. It must not claim perfect recognition, handwriting support, legal-grade scans, automatic understanding, or universal compatibility.

## 2. Target Users

### Primary target user

An Android user who personally manages a small but important collection of paper documents and wants to retrieve them later without uploading them to a third-party document cloud.

Typical characteristics:

- owns or regularly uses an Android phone;
- handles approximately 5–100 active personal documents;
- may have intermittent, expensive, or unavailable connectivity;
- values simple retrieval more than advanced document-management functions;
- is willing to scan deliberately if the result is trustworthy;
- may use English, Hindi, or a mixture of Latin and Devanagari text; and
- is not expected to understand OCR, encryption, file systems, or document-management terminology.
- is at least 13 years old.

### Representative user groups

These are contexts, not separate product editions:

- households preserving bills, letters, certificates, receipts, and records;
- students aged 13 and above keeping printed notes, notices, and academic papers;
- self-employed people retaining invoices, forms, and client papers; and
- people who currently use camera photos as an unreliable document archive.

### Users not targeted by the MVP

- organizations requiring shared repositories, roles, audit logs, retention rules, or administration;
- professional archivists requiring lossless or certified reproduction;
- users digitizing books or high-volume document backlogs;
- people under 13 years of age;
- users whose primary material is handwritten;
- users requiring automatic extraction of regulated financial, health, identity, or legal fields; and
- users seeking cross-device or web access.

## 3. User Problems

### P1. Physical documents are difficult to retrieve

Paper depends on location and memory. A person may remember a phrase, name, or number but not where the document was stored.

### P2. Camera photos are not a document system

Ordinary photos include perspective distortion, poor cropping, shadows, unrelated background, and no content index. They become mixed with personal photographs and are difficult to find later.

### P3. Existing scanning products often ask for too much

Accounts, broad storage permissions, cloud upload, recurring payments, ads, and unclear data handling can be disproportionate to the simple job of preserving and finding a personal paper.

### P4. Search usually stops at the filename

A person often remembers text inside a document rather than its assigned title. Without OCR-backed content search, digitization does not solve retrieval.

### P5. Users do not know who controls the digital copy

Cloud-first products can make storage location, secondary data use, account dependency, deletion, and export hard to understand. Sensitive documents amplify this uncertainty.

### P6. OCR failure is often hidden

Recognition can fail because of handwriting, low light, blur, unusual layout, mixed scripts, or poor printing. If the product behaves as though uncertain text is correct, search becomes unreliable and trust erodes.

### P7. A local-only product creates a loss risk

Keeping documents only on the device protects privacy but exposes the user to device loss, uninstall, storage clearing, or hardware failure. The MVP must state this tradeoff plainly. Users who want recoverability can create a versioned encrypted archive through an Android system destination, without a Patram account or Patram cloud.

## 4. MVP Goals

### G1. Deliver the complete core loop

A new user can scan, OCR, review and edit recognized text, approve a title, save, search, open, export, and delete a document without an account, training, or network connection.

### G2. Make retrieval meaningfully better than a photo gallery

A user can find a saved document using remembered printed text, not only its title or scan date.

### G3. Make control understandable

Users know that Local Only is the default, Patram never uploads documents to a Patram endpoint, and local documents cannot survive app deletion or device loss unless the user has created an external encrypted backup or ordinary export.

### G4. Earn trust through quality

The app must be stable, responsive, accessible, battery-conscious, storage-conscious, and honest about OCR limits.

### G5. Validate a real repeat need

The MVP should prove that users return to retrieve documents after the original scan session. Scanning alone is not sufficient evidence of product value.

### G6. Pass Google Play review without policy debt

The launch build, listing, permissions, privacy policy, Data safety declaration, signing, target API, testing, and developer verification must meet the requirements in effect at submission.

### Explicit non-goals

- maximizing time spent in the app;
- maximizing the number of scans regardless of later retrieval;
- replacing a cloud drive;
- proving a generative-AI use case;
- serving enterprise document management;
- launching a subscription; or
- matching established scanner apps feature for feature.

## 5. Success Metrics

Patram will not collect document images, OCR text, titles, filenames, search queries, or behavioral profiles for measurement. Product metrics must be gathered through consented closed-beta research, Play Console aggregate data, privacy-safe usability studies, and non-content technical diagnostics.

### North-star outcome

**Delayed successful retrieval rate:** At least 70% of activated closed-beta participants can find and open a previously scanned document using remembered title or content text on a different day, without assistance.

This measures Patram's promised outcome rather than time spent.

| Area | Metric | MVP target | Measurement method |
|---|---|---:|---|
| Activation | Participants who save their first searchable document during the first session without assistance | ≥ 70% | Observed closed-beta session |
| Time to value | Median time from first launch to a saved one-page searchable document | ≤ 90 seconds | Consented usability instrumentation or observation |
| Capture completion | Started scan sessions that produce a saved document in controlled beta testing | ≥ 90% | Privacy-safe event count; no content |
| Retrieval | Participants who find the intended document within 30 seconds using a remembered term | ≥ 80% | Retrieval benchmark and usability study |
| OCR — Latin | Character accuracy on the approved clear-print benchmark | ≥ 95% | Offline test corpus |
| OCR — Devanagari | Character accuracy on the approved clear-print benchmark | ≥ 90% | Offline test corpus |
| OCR — mixed script | Character accuracy on the approved clear-print mixed Latin–Devanagari benchmark | ≥ 88% | Offline test corpus |
| Search | Correct-document recall for supported clear-print benchmark queries | ≥ 90% | Offline test corpus |
| Trust | Participants who correctly understand where documents are stored and what uninstall does | ≥ 85% | Post-task comprehension check |
| Control | Participants who can export and permanently delete a document without assistance | ≥ 90% | Usability test |
| OCR control | Participants who can identify and correct a planted OCR error before save without assistance | ≥ 90% | Usability test |
| Recovery | Participants who choose Encrypted Backup and can create, validate, and restore an archive without assistance | ≥ 85% | Recovery drill |
| Stability | User-perceived crash rate | < 0.50% | Android vitals |
| Responsiveness | User-perceived ANR rate | < 0.20% | Android vitals |
| Data integrity | Completed saves that later fail to open correctly | < 0.10% | Test corpus and consented error diagnostics |
| Privacy | Document-content network transmissions initiated by Patram | 0 | Network audit and release test |
| Permission restraint | Broad media or all-files permissions requested | 0 | Manifest and Play pre-review check |
| Store quality | Average public rating after the first 100 genuine ratings | ≥ 4.3 | Play Console; guardrail, not north star |

### Metric guardrails

- Search terms, OCR content, thumbnails, titles, exported filenames, and document types must never appear in analytics or logs.
- The team must not add content collection merely to make a metric easier to calculate.
- Ratings prompts, if ever considered after MVP, must not select only satisfied users or obstruct the task. v1 contains no custom rating prompt.
- A metric improvement does not justify a violation of the Constitution or Product Principles.

## 6. Functional Requirements

### MVP feature test

Every included capability must satisfy at least one of these conditions:

1. Without it, the scan-to-retrieval loop cannot be completed.
2. Without it, Patram's promise of security or control would be materially false.
3. Without it, the app would be unfit for public Google Play launch.

### Requirement summary and v1 justification

| ID | MVP capability | Priority | Why it belongs in v1 |
|---|---|---|---|
| FR-01 | Account-free local workspace and first-run explanation | P0 | Establishes control, prevents false cloud expectations, and removes account friction from the first scan. |
| FR-02 | Multi-page physical document capture | P0 | A physical document cannot be transformed without dependable input; common documents contain more than one page. |
| FR-03 | Page review and correction | P0 | Crop, orientation, order, and legibility determine OCR quality and whether the digital copy can be trusted. |
| FR-04 | On-device printed-text recognition | P0 | This is the minimum intelligence required to make document contents searchable. |
| FR-05 | Reviewed text, suggested title, local save, and search index | P0 | Gives the user control over machine-produced text before it becomes the durable search record. |
| FR-06 | Library and content search | P0 | Retrieval is the core differentiation from ordinary camera photos. |
| FR-07 | Document viewer | P0 | Users must verify, read, and navigate what they saved. |
| FR-08 | Searchable PDF export through system UI | P0 | Export prevents lock-in and makes “fully control” credible. |
| FR-09 | Trash, restore, and permanent deletion | P0 | Combines reversibility with a clear right to remove data. |
| FR-10 | Device-authenticated app lock and privacy shielding | P0 | Personal papers can be sensitive; local storage alone does not protect an unlocked device. |
| FR-11 | Privacy, storage, language, and erase controls | P0 | Users need one understandable place to see product boundaries and exercise control. |
| FR-12 | English and Hindi interface quality | P0 | The initial Indian launch cannot treat Hindi as an afterthought while claiming linguistic respect. |
| FR-13 | Optional user-controlled encrypted backup and restore | P0 | Provides a recovery path from device loss without changing Local Only as the default or introducing Patram cloud infrastructure. |

All P0 requirements are launch-blocking. There are no P1 “nice-to-have” features in the MVP. If time is insufficient, launch moves; the MVP does not silently widen its promise while dropping control or quality.

### FR-01 — Account-free local workspace and first-run explanation

- The app must not require or offer account creation in v1.
- First launch must present one concise screen, not a promotional carousel.
- The screen must explain:
  - Local Only is the default and keeps documents and reviewed text on this device;
  - Encrypted Backup creates a user-controlled encrypted archive through an Android system destination, not a Patram account or Patram cloud;
  - uninstalling the app, clearing its storage, losing the device, or device failure can permanently remove documents that have not been exported or included in a current encrypted backup;
  - exports leave Patram's protection and are governed by the chosen destination; and
  - OCR can contain mistakes.
- Onboarding must present two backup strategies with **Local Only** preselected:
  - **Local Only**; and
  - **Encrypted Backup (future-ready)**.
- “Future-ready” means the archive is versioned and restorable by later compatible Patram versions. It does not mean automatic cloud upload, synchronization, or a Patram-hosted service.
- Selecting Encrypted Backup must lead to user-controlled archive setup through Android's system document provider. Selecting Local Only must not trigger repeated pressure to change.
- A fresh installation must offer **Restore encrypted backup** without requiring account creation.
- The user must choose English or Hindi; the device language may be the preselected suggestion.
- Camera access, if required by the chosen capture implementation, must not be requested until the user starts scanning.
- After first-run completion, the user lands in the Library.
- Returning users land in the locked state when app lock is active, otherwise the Library.

### FR-02 — Multi-page physical document capture

- The primary empty-state and Library action must begin scanning in one tap.
- A document may contain 1–25 pages.
- Capture must work without network access.
- The capture experience must provide clear document-boundary guidance and immediate capture feedback.
- It must support flash control when the device and capture method permit it.
- It must detect a probable page boundary and orientation; the user remains able to correct both.
- It must warn when the captured page is likely too blurred, dark, bright, or incomplete for dependable OCR, without preventing the user from keeping it.
- A user may add, retake, or cancel before saving.
- Cancellation must state whether unsaved pages will be discarded.
- Patram must not retain cancelled captures.

### FR-03 — Page-image review and correction

- Before OCR, the user can review every captured page image.
- The user can crop, rotate, reorder, retake, and remove pages.
- Patram offers only two visual treatments in v1: **Original** and **Enhanced for readability**.
- The selected treatment must be previewed before save.
- Enhancement must not invent, remove, or rewrite visible document content.
- The page order approved for OCR becomes the document and export order.
- The Continue to Text Recognition action remains disabled when no pages remain.
- Unsaved review state must survive a brief system interruption when the operating system permits it.

### FR-04 — On-device printed-text recognition

- OCR must run on the device for printed Latin and Devanagari scripts.
- The core OCR models required for the supported scripts must be available for first use without a runtime network download.
- OCR must not upload page images or extracted text.
- The interface must describe the result as recognized text, not verified truth.
- Recognition runs after the user approves the reviewed page images and before the document is saved.
- OCR progress must identify the current page and completed page count.
- The user can cancel OCR and return to page-image review without losing captured pages.
- Every OCR result must enter a page-by-page Text Review state before title suggestion or Save becomes available.
- The Text Review state must show the page image and its recognized text together, allow the text to be edited, and preserve Latin, Devanagari, digits, punctuation, and line breaks.
- The user may explicitly accept all recognized text without opening every page individually; failed or low-confidence pages must remain visibly identified so acceptance is informed rather than silent.
- A page on which OCR fails must show an empty editable text state labeled “Text not recognized,” with Retry and manual-entry options.
- OCR results must retain page association so search can open the relevant page.
- v1 makes no handwriting-recognition promise.
- Patram must never silently replace the visible scanned page with reconstructed text.

### FR-05 — Reviewed text, suggested title, local save, and search index

- After every page has entered Text Review, the user can accept or edit the recognized text page by page.
- Patram suggests a title only after Text Review, using the final reviewed text:
  - use the first meaningful text line when suitable; otherwise
  - use “Document — [local date and time].”
- The title suggestion must be labeled as a suggestion and remain editable.
- Save becomes available only after the title step has been shown; empty page text is allowed when recognition failed or the document contains no printed text.
- Saving creates one local document containing ordered page images, final page-level reviewed text, the approved title, creation time, and page count.
- All document content and derived data must be stored in protected app-private storage.
- A user-authored title always overrides the suggestion.
- The local search index must use the final reviewed text and approved title and must be available immediately after save without requiring the app to restart.
- A save must be atomic from the user's perspective: interruption must produce either a recoverable draft or a valid saved document, never a silently corrupted entry.
- Duplicate detection is not included in v1.

### FR-06 — Library and content search

- The Library is the single primary destination; v1 requires no bottom navigation.
- The Library displays documents newest first.
- Each row shows a small page thumbnail, title, scan date, and page count.
- Search is visible from the Library without entering a separate navigation branch.
- Search matches approved titles and final reviewed text using Unicode-normalized, case-insensitive matching where the script supports case.
- Search supports complete words and partial terms of three or more characters.
- Results show the document title, relevant page number, and a short text snippet with the match emphasized.
- Selecting a result opens the document at the most relevant page.
- Search returns no trashed documents.
- Empty states distinguish “no documents,” “no match,” and “a recoverable draft awaits review.”
- Folders, tags, favorites, custom sort, saved searches, and semantic search are excluded.

### FR-07 — Document viewer

- The viewer displays the scanned pages in their saved order.
- Users can move between pages, zoom, and return to the Library using native Android navigation behavior.
- The viewer displays title, page count, and scan date.
- The title can be edited from the viewer.
- A document opened from search starts on the matched page.
- Export and Delete are available from an overflow or clearly labeled action area; they must not compete visually with reading.
- Post-save page insertion, page replacement, annotation, and further OCR text editing are excluded from v1. The required text review occurs before the initial save.

### FR-08 — Searchable PDF export through system UI

- The user can export one document at a time as a searchable PDF.
- Export must occur on-device.
- The PDF must preserve visible page order and page imagery and include the final reviewed text for each page as its searchable text layer.
- Edited text must remain searchable and copy in logical reading order. Exact visual glyph alignment is not promised after user edits; the image remains the authoritative visual record.
- The default filename derives from the user-visible title and removes invalid filename characters.
- Patram must use Android's system document destination or Sharesheet rather than request broad file access.
- Before the first export, Patram must explain once that copies outside Patram are no longer protected or deleted by Patram.
- Export cancellation must leave the local document unchanged.
- Temporary export material must be removed after the transfer or expiry of its system grant.
- Batch document export, image export, and plain-text export are excluded. The only collection archive in v1 is the encrypted backup defined by FR-13.

### FR-09 — Trash, restore, and permanent deletion

- Delete moves a document to on-device Trash and removes it from normal Library search.
- The deletion message must state that the document will be permanently removed after 30 days unless restored earlier.
- Trash shows the remaining retention period for each document.
- A user can restore a document to the Library.
- A user can permanently delete an individual document immediately.
- A user can empty Trash after a consequence-specific confirmation.
- Expired documents are purged on the next suitable app run; no persistent background wake-up is required solely for deletion timing.
- Permanent deletion removes the document images, OCR text, index entries, thumbnails, and recoverable app references.
- Patram must not claim forensic erasure from flash storage or copies exported elsewhere.

### FR-10 — Device-authenticated app lock and privacy shielding

- When the device has a secure screen lock, first-run setup must offer Patram lock as the recommended default.
- App lock uses the device's supported biometric or device credential. Patram must not create or store a separate password or PIN in v1.
- When enabled, authentication is required after Patram leaves the foreground for at least one minute or the screen is locked.
- Failed or cancelled authentication leaves all document content hidden.
- If no secure device credential exists, Patram explains that app lock is unavailable and offers the Android system path to create one; it must not imply protection that does not exist.
- Patram must obscure document content and thumbnails in the Android recent-apps preview.
- Foreground screenshots remain under user control in v1; background previews do not.
- Export must not bypass authentication when the app is locked.

### FR-11 — Privacy, storage, language, and erase controls

The Settings screen contains only MVP controls and factual information:

- app language: English or Hindi;
- app lock on/off;
- current Patram storage use;
- number of active and trashed documents;
- selected backup strategy, encrypted-backup status, and access to Back up now / Restore backup when Encrypted Backup is selected;
- a plain-language “Where your documents live” explanation;
- privacy policy;
- open-source notices and app version;
- support contact or external support page; and
- “Erase all Patram documents and data.”

Erase All must:

- require device authentication when available;
- name what will be removed;
- warn that exported copies are unaffected;
- require an explicit final confirmation; and
- return Patram to a first-run empty state after completion.

No general personalization, theme chooser, notification settings, account settings, or analytics settings belong in v1.

### FR-12 — English and Hindi interface quality

- Every Patram-owned screen, error, privacy explanation, and store-facing support text must be available in English and Hindi at launch.
- Hindi must be reviewed by a fluent human reviewer for meaning, tone, truncation, and natural usage.
- User-authored titles and recognized text must render mixed Latin and Devanagari correctly.
- Layout must withstand text expansion and font scaling in both languages.
- A missing Hindi string must fall back visibly during testing and must block production release; production must not silently mix languages because of missing translations.

### FR-13 — Optional user-controlled encrypted backup and restore

- Local Only is the preselected default and requires no backup setup.
- Encrypted Backup is optional and user-initiated. It creates a single versioned archive containing active documents, Trash, page images, final reviewed text, titles, indexes required for restore, and necessary non-sensitive settings.
- The archive must be encrypted and integrity-protected on-device before Patram hands it to Android's system document provider.
- Patram must not request `INTERNET` permission or authenticate to or connect directly with a storage service. It may retain only the system URI grant required to update the user-selected archive and must not use the provider identity for analytics, profiling, or product behavior.
- Encrypted Backup setup must explain:
  - the archive is outside Patram after system handoff;
  - Patram cannot recover a forgotten recovery passphrase;
  - a backup becomes stale after later document changes until the user runs Back up now again; and
  - Local Only remains active if setup is cancelled.
- The user creates and confirms a recovery passphrase of at least 12 Unicode characters. Patram must reject a shorter or mismatched passphrase without transmitting or storing the passphrase in recoverable plaintext.
- Patram must request the recovery passphrase for every Back up now operation and must not persist it after that operation. A passphrase that cannot authenticate an existing destination archive must never overwrite that archive.
- The user chooses the archive destination through Android's system Create Document surface.
- Settings must show **Not created**, **Current**, or **Changes not backed up**, plus the last successful backup time when applicable.
- Back up now must replace or create the selected archive atomically where the destination supports it; failure must leave the previous valid archive intact where the provider permits.
- Restore must be available from first-run and Settings through Android's system Open Document surface.
- Before restore, Patram must authenticate and validate the archive version and integrity. A wrong passphrase, corrupt archive, unsupported future version, or insufficient storage must not alter the current collection.
- Restore replaces the current local collection only after validation, an explicit consequence-specific confirmation, and successful staging. Cancellation or failure must leave existing data unchanged.
- Creating, validating, and restoring an archive must work without Patram network access. A destination provider may independently require connectivity; Patram must not claim that provider transfer succeeded.
- Automatic backup, background upload, Patram-hosted storage, cross-device sync, shared backup, and backup scheduling are outside v1.

## 7. Non-functional Requirements

### NFR-01 — Privacy and data boundary

- Patram v1 must have no account system, document server, cloud storage, advertising SDK, or behavioral analytics SDK.
- Patram must not request Android's broad photo/video permissions or all-files access.
- Patram must not transmit document images, reviewed text, titles, filenames, search queries, thumbnails, or metadata to Patram or a third-party network endpoint. The only off-app document transfers are explicit user-directed PDF export and encrypted-backup handoff through Android system surfaces.
- The MVP must not declare `android.permission.INTERNET` in the app manifest, any build variant intended for Play release, or any merged dependency manifest. This is a release-blocking manifest check with no exception in PRD v1.1.
- Privacy policy and support links must open through the system browser. Encrypted backup and restore must use Android's system document provider; any network activity performed by a destination provider occurs outside Patram's process and permission boundary.
- Third-party libraries must be inventoried and verified not to collect document or behavioral data.
- Android automatic backup must exclude all document content, OCR data, indexes, keys, thumbnails, and sensitive preferences so content is not copied to a cloud account without explicit user action.
- Logs and crash diagnostics must contain only non-content error codes and coarse technical context.
- Clipboard use is excluded from v1 because no extracted-text copy feature is included.

### NFR-02 — Security

- Document pages, OCR text, titles, thumbnails, and indexes must be encrypted at rest with key material protected by Android platform security.
- Decrypted temporary data must be minimized, scoped to the operation, and removed promptly.
- No document content may appear in logs, analytics, notifications, recent-app previews, or exception messages.
- App lock must rely on system authentication and fail closed.
- Encrypted backup archives must use authenticated encryption, a unique cryptographically secure salt and nonce material, a memory-hard passphrase derivation function, and a versioned format. Algorithm and parameter selection belongs to architecture review, but proprietary cryptography is prohibited.
- A recovery passphrase must never be written to logs, analytics, the archive, recoverable plaintext storage, or a remote service.
- Passphrase and derived-key material must be retained in memory only for the active backup or restore operation and cleared on completion or cancellation to the extent the platform permits.
- Archive validation and restore must be fail-safe: no current data is replaced until authentication, integrity, version, capacity, and staging checks succeed.
- Export grants must be limited to the selected destination and duration needed.
- The release must complete a documented threat review covering device theft, unlocked-device access, malicious destination apps, temporary files, backups, logs, dependency compromise, and deletion semantics.
- Production release requires no unresolved critical or high-severity security finding that could expose document content or destroy user work.
- Security language must avoid absolute claims such as “unhackable,” “perfectly secure,” or “forensic deletion.”

### NFR-03 — Offline operation

After installation, these functions must work with airplane mode enabled:

- first-run completion;
- capture and page review;
- Latin and Devanagari OCR;
- save and title editing;
- Library browsing and search;
- viewing, trash, restore, and permanent deletion; and
- generation of an exportable searchable PDF;
- OCR Text Review and title approval; and
- creation and restore of an encrypted backup when the selected Android document destination is locally available.

The final handoff to a remote export or backup destination may naturally require that destination provider's connectivity. Patram must distinguish completion of its encrypted file generation and system handoff from the provider's transfer status.

### NFR-04 — Performance budgets

#### Representative physical benchmark devices

| ID | Device | Required configuration | Benchmark role |
|---|---|---|---|
| BD-1 | Xiaomi Redmi Note 9 | Indian 4 GB / 64 GB variant, MediaTek Helio G85, stock Android 10 release image | Minimum-OS and primary lower-bound performance gate ([official specification](https://www.mi.com/in/redmi-note-9/specs/)) |
| BD-2 | Samsung Galaxy A14 5G | Indian 4 GB variant, stock Android 13 release image | Representative low-cost Samsung compatibility and camera/OCR gate |
| BD-3 | Google Pixel 6a | 6 GB RAM, Google Tensor, final public Android 16 image | Target-API, current-platform, biometric, and system-behavior gate ([official specification](https://support.google.com/pixelphone/answer/7158570?hl=en-GB)) |

Performance results are valid only when recorded from a signed release build on physical devices with at least 20% free storage, battery between 40% and 80%, battery health at least 85%, ambient temperature 22–26°C, and no charging, screen recording, debugger, or unrelated foreground application. Airplane mode is enabled except when explicitly testing a system destination provider. The build fingerprint, Patram version, battery health, free storage, and corpus version must be recorded with every result.

BD-1 is the binding performance floor. BD-2 and BD-3 must pass all functional, data-integrity, accessibility, and compatibility criteria and must not be slower than BD-1 for the same fixed corpus. Short operations require 30 runs after five warm-up runs; 25-page and backup operations require 10 runs after one warm-up run. Percentiles are calculated from those recorded runs without discarding failures.

| Operation | MVP budget |
|---|---:|
| Cold launch to usable Library, app lock off | p75 ≤ 2.0 seconds; p95 ≤ 3.0 seconds |
| Warm launch to usable Library | p95 ≤ 1.0 second |
| Capture acknowledgement after shutter | p95 ≤ 500 ms |
| Page review interaction response | p95 ≤ 100 ms to visible feedback |
| OCR for one clear A4 page | p50 ≤ 3 seconds; p90 ≤ 8 seconds |
| OCR for the 25-page Latin maximum corpus | p90 ≤ 150 seconds end to end |
| OCR for the 25-page Devanagari or mixed-script maximum corpus | p90 ≤ 180 seconds end to end |
| Load Text Review after 25-page OCR | p90 ≤ 2 seconds to first editable page |
| Move between OCR text-review pages | p95 ≤ 150 ms to editable content |
| Save and index a reviewed 25-page document after title approval | p90 ≤ 10 seconds |
| Search across 100 documents / 500 pages | p95 ≤ 250 ms |
| Open a 25-page document | p95 ≤ 2 seconds to first readable page |
| Export a reviewed 25-page searchable PDF | p90 ≤ 45 seconds |
| Create encrypted backup of 100 documents / 500 pages | p90 ≤ 180 seconds |
| Validate and restore encrypted backup of 100 documents / 500 pages | p90 ≤ 240 seconds after correct passphrase entry |
| Acknowledge cancellation of OCR, export, backup, or restore | p95 ≤ 1 second |
| Peak memory during 25-page processing | ≤ 300 MB on reference device |
| Play-delivered initial download size | ≤ 40 MB on reference architecture |

Progress must be shown honestly for work exceeding one second. The user must be able to leave processing without losing captured, reviewed, or already-saved work. A maximum-size operation must not produce an ANR, process death, unhandled low-memory failure, or Android severe thermal state.

#### OCR and retrieval benchmark datasets

All benchmark material must be synthetic, public-domain, or explicitly licensed for testing and must contain no real personal, financial, health, identity, or confidential data.

| Dataset | Fixed composition | Purpose |
|---|---|---|
| PATRAM-OCR-LATN-v1 | 300 printed pages, primarily English Latin text, spanning receipts, bills, certificates, letters, notices, forms, tables, and mixed alphanumeric identifiers | Latin OCR accuracy and search retrieval |
| PATRAM-OCR-DEVA-v1 | 300 printed Hindi Devanagari pages across the same document categories | Devanagari OCR accuracy and search retrieval |
| PATRAM-OCR-MIX-v1 | 150 pages containing meaningful Latin–Devanagari mixtures, dates, currency, phone-like numbers, reference codes, and tables | Mixed-script behavior, ordering, and Unicode integrity |
| PATRAM-PERF-25-v1 | Three fixed 25-page documents: Latin, Devanagari, and mixed script, captured on BD-1, BD-2, and BD-3 | Maximum-document timing, memory, battery, export, and cancellation |
| PATRAM-BACKUP-100-v1 | 100 documents / 500 pages derived from the three OCR corpora, with fixed titles, reviewed text, Trash state, and expected archive manifest | Backup creation, integrity, wrong-passphrase safety, and restore timing |

For each OCR corpus, 60% of pages are clean, evenly lit, and close to planar; 40% deliberately include bounded real-world difficulty such as mild skew, uneven light, folds, stamps, dense tables, low contrast, or mixed font sizes. Blur or damage that makes ground truth ambiguous is excluded from accuracy scoring and retained only for failure-state testing. Handwriting is excluded.

Every source page in the three OCR corpora must be captured once on BD-1, BD-2, and BD-3 using the Patram capture flow, producing 2,250 scored page images. Results are reported separately for each device and as an overall total; every device must meet the published threshold on the locked clear-print partition, so a strong device cannot hide a failing device.

Ground truth must be independently transcribed by two fluent reviewers and adjudicated on disagreement. Text is normalized to Unicode NFC, line endings are normalized, and runs of whitespace are collapsed before character-error-rate scoring; letters, matras, digits, punctuation, and currency symbols remain scored. Character accuracy is `1 − character error rate`, bounded at zero for reporting. The versioned corpus manifest, ground-truth files, query set, and capture files must have recorded SHA-256 hashes. The locked 20% test partition must not be used to tune thresholds or product behavior.

Raw OCR accuracy targets are measured before user correction. Retrieval uses a fixed set of 500 queries: at least 35% Latin words, 35% Devanagari words, 20% mixed alphanumeric identifiers, and 10% dates or currency values. The text-review usability target is measured separately by planting known errors and observing correction before Save.

### NFR-05 — Storage efficiency

- Median stored size for a clear A4 text page must be ≤ 1.5 MB while remaining readable at ordinary zoom and suitable for OCR.
- Temporary capture and export files must not remain after cancellation, completion, or expiry.
- Index and thumbnail growth must remain small relative to source page images.
- Before starting a scan, Patram must detect when available storage is unlikely to safely complete the operation and explain the minimum recovery action.
- A failed low-storage save must preserve a recoverable state when technically possible and must never create a Library entry that cannot open.
- Patram must meet its Library, search, backup, and restore budgets with the fixed 100-document / 500-page benchmark. v1 makes no scalability promise beyond that benchmark and imposes no artificial document-count paywall or hard stop.

### NFR-06 — Battery efficiency

- A complete 25-page capture, enhancement, OCR, text review traversal, save, and indexing benchmark must consume no more than 5% of BD-1's healthy battery under the NFR-04 test conditions, excluding time spent by the human editing text.
- Patram must not poll, maintain unnecessary wake locks, or run periodic background work.
- OCR and export work must stop or safely pause when the user cancels it.
- Trash expiry should be applied during suitable app execution rather than wake the device solely to purge.
- No background document upload or synchronization exists in v1.

### NFR-07 — Reliability and data integrity

- User-perceived crash rate target: < 0.50%.
- User-perceived ANR rate target: < 0.20%.
- The release must remain below Google Play's current bad-behavior thresholds of 1.09% user-perceived crash rate and 0.47% user-perceived ANR rate. These thresholds affect Play visibility and must be rechecked at submission ([Android vitals](https://developer.android.com/topic/performance/vitals/index.html)).
- Saves, title updates, trash moves, restores, and permanent deletion must be transactionally consistent from the user's perspective.
- Process death, rotation, backgrounding, low memory, and interrupted export must be included in release testing.
- No test case may produce a document entry that appears valid but cannot open without a clear recovery state.
- Migration testing is required for every schema or storage change after the first production build; updates must not silently lose existing documents.

### NFR-08 — Accessibility

- All core flows must be usable with TalkBack.
- Touch targets must be at least 48 × 48 dp unless a larger surrounding target provides the same action.
- Text and meaningful controls must meet accessible contrast; meaning must not depend on color alone.
- The interface must remain usable at 200% font scaling without clipped critical text or unreachable actions.
- Capture guidance must not rely on sound, motion, or color alone.
- Focus order, labels, roles, errors, progress, and state changes must be announced meaningfully.
- Motion must respect the system's reduced-motion setting.
- An accessibility failure blocking a core outcome is release-blocking.

### NFR-09 — Android compatibility and native behavior

- Minimum supported OS: Android 10 (API 29).
- Target API for launch: Android 16 (API 36), avoiding an immediate compliance migration when Google Play's 31 August 2026 requirement takes effect ([Target API policy](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL)).
- Core behavior must be tested through Android 16, including system back, predictive back where applicable, rotation, process recreation, permissions, biometric/device credential flows, system Sharesheet, and document destinations.
- Patram must use Android system pickers and destinations rather than broad storage access.
- The app must behave correctly on supported phones with and without biometric hardware, secure device credentials, flash, and Google Play services.
- Tablet-specific layouts, foldable optimization, ChromeOS, Android TV, Wear OS, XR, and Automotive are outside the v1 support promise. The phone layout must remain functional if Play makes the app installable on a larger screen, or distribution must be limited honestly.

### NFR-10 — Google Play launch compliance

Requirements must be revalidated immediately before submission because Play policy changes over time.

- Publish an Android App Bundle; Google Play has required AAB for new apps since August 2021 ([Android publishing guidance](https://developer.android.com/studio/publish/)).
- Use Play App Signing and protect Play Console access with two-step verification ([Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756?hl=en)).
- Complete developer identity verification and package-name registration applicable to the account ([Play package registration](https://support.google.com/googleplay/android-developer/answer/16984799?hl=en)).
- Complete an accurate Data safety form and provide a public, non-geofenced HTML privacy policy linked both in Play Console and inside Patram, even if Patram collects no user data ([Data safety requirements](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en), [Developer Program Policy](https://support.google.com/googleplay/android-developer/answer/17105854?hl=en)).
- The privacy policy and Data safety form must include every third-party SDK's actual behavior.
- Declare the target age groups as 13–15, 16–17, and 18+. Store metadata and the app must not target children under 13. Complete and maintain every Families-policy declaration or obligation applicable to teenagers in each launch region; legal review must confirm regional child-privacy implications before production submission ([Google Play Families policy](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en)).
- Do not request `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, or `MANAGE_EXTERNAL_STORAGE`. If image import is added later, use the Android system Photo Picker unless broad access becomes genuinely core and policy-approved ([Photo and Video Permissions policy](https://support.google.com/googleplay/android-developer/answer/14115180?hl=en-CA)).
- Provide complete store metadata, support contact, content rating, app-access declaration, ads declaration, target-audience declaration, and any other App content forms active at submission.
- Store screenshots and descriptions must show actual v1 behavior and disclose material limits.
- Run Play pre-review checks and resolve broken-functionality, compatibility, policy, and app-content issues before production ([Google Play functionality policy](https://support.google.com/googleplay/android-developer/answer/9898783?hl=en)).
- If the developer account is a personal account created after 13 November 2023, complete a closed test with at least 12 continuously opted-in testers for 14 days and obtain production access before launch ([Testing requirement](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)).
- Verify the developer account and package registration early enough for the 2026 Android developer-verification rollout where applicable ([Developer verification](https://support.google.com/android-developer-console/answer/16561738?hl=en)).

### NFR-11 — Quality assurance

The production candidate must pass:

- unit and integration coverage for document state, indexing, search, trash, export, and migrations;
- device testing across the supported OS range and representative low-, mid-, and high-capability devices;
- OCR benchmark testing across Latin, Devanagari, mixed script, low contrast, skew, blur, tables, stamps, and unsupported handwriting;
- locked-corpus verification using PATRAM-OCR-LATN-v1, PATRAM-OCR-DEVA-v1, PATRAM-OCR-MIX-v1, PATRAM-PERF-25-v1, and PATRAM-BACKUP-100-v1 on BD-1, BD-2, and BD-3;
- page-by-page OCR Text Review tests covering correction, empty recognition, Unicode integrity, process recreation, and prevention of unreviewed indexing;
- encrypted-backup tests covering correct and wrong passphrases, tampering, truncation, unsupported versions, insufficient storage, cancelled restore, destination revocation, previous-archive preservation, and full collection equality after restore;
- accessibility review with TalkBack and large text;
- permission and privacy audit;
- offline-first test with airplane mode from first launch;
- low-storage, low-memory, interrupted-process, and corrupted-input tests;
- export interoperability tests with common Android PDF viewers and destinations;
- static dependency, license, and vulnerability review;
- internal and closed Play testing; and
- a release checklist signed by product, engineering, design, security, and QA owners.

### NFR-12 — Supportability and maintenance

- Every user-facing failure state must map to a stable non-content error code usable by support.
- Support can explain storage, export, encrypted backup, restore, deletion, OCR limits, text review, app lock, and recovery without requesting the user's document or recovery passphrase.
- Third-party dependencies must have a clear owner, license, update path, and replacement plan.
- No launch-critical function may depend on an undocumented or abandoned dependency.
- Privacy policy, supported versions, OCR limitations, and known issues must remain consistent across the app, store listing, and support material.

## 8. Screen Inventory

Patram v1 has one primary destination and eight supporting screens. System surfaces are used where Android already provides the trusted interaction.

| ID | Screen | Purpose | Essential content/actions | Explicitly excluded |
|---|---|---|---|---|
| S-01 | Welcome & Privacy | Establish language, age scope, storage strategy, and recovery terms before trust is assumed | English/Hindi choice, 13+ notice, Local Only default, Encrypted Backup option, Restore encrypted backup, loss warning, OCR limitation, app-lock recommendation, Continue | Marketing carousel, sign-in, personalization quiz |
| S-02 | Library | Primary home and retrieval surface | Scan, search, recent documents, recoverable-draft state, empty/no-match states, Settings entry, Trash entry | Folders, tags, favorites, custom sorting, promotions |
| S-03 | Capture | Photograph one or more pages | Boundary guidance, shutter, page count, flash when available, cancel | Gallery import, batch camera-roll import, novelty capture modes |
| S-04 | Page Review | Correct page images before OCR | Crop, rotate, reorder, retake, remove, add page, Original/Enhanced, Continue to Text Recognition | Annotations, signatures, redaction, filters beyond two modes |
| S-05 | Text Review & Title | Put OCR under user control before save | OCR progress, page image, editable recognized text, Retry/manual entry, page completion, suggested editable title, Save | New AI output, summary, classification, post-save text editing |
| S-06 | Document Viewer | Read and act on a saved document | Page navigation, zoom, title, date, page count, Export, Delete | Text editor, page editing after save, collaboration |
| S-07 | Trash | Recover accidental deletion or remove permanently | Restore, delete now, empty Trash, retention countdown | Archival rules, custom retention periods |
| S-08 | Settings & Privacy | Explain boundaries and provide essential controls | Language, app lock, storage, backup strategy/status, Back up now, Restore backup, privacy policy, support, notices, version, erase all | Themes, accounts, notification controls, analytics controls, automatic backup schedule |
| S-09 | Locked State | Prevent access until device authentication succeeds | System biometric/device credential prompt, retry/cancel | Patram PIN, password recovery, security theatre |

### System surfaces, not Patram screens

- Android camera permission prompt, only if technically required at the moment of scan.
- Android device credential or biometric UI.
- Android system document destination and Sharesheet for export.
- Android system Create Document and Open Document surfaces for encrypted backup and restore.
- Android system browser for privacy policy and support pages.
- Android settings path for creating a secure device lock.

## 9. Navigation Flow

Patram uses a shallow, single-stack structure. The Library is home. Scan is the primary action. Settings and Trash are secondary destinations. No bottom navigation is justified for one primary destination.

```mermaid
flowchart TD
    A["Launch"] --> B{"First launch?"}
    B -- "Yes" --> C["Welcome & Privacy"]
    B -- "No" --> D{"App lock enabled?"}
    C -- "Local Only or backup setup complete" --> E["Library"]
    C -- "Restore encrypted backup" --> T["System Open Document"]
    T --> U["Validate and restore archive"]
    U -- "Success" --> E
    D -- "Yes" --> F["System authentication"]
    D -- "No" --> E
    F -- "Success" --> E
    F -- "Cancel or fail" --> G["Locked State"]

    E --> H["Capture"]
    H --> I["Page Review"]
    I -- "Continue" --> J["On-device OCR"]
    J --> K["Review / Edit Text"]
    K --> L["Suggested Title"]
    L -- "Save" --> M["Document Viewer"]
    M --> E

    E --> V["Search results in Library"]
    V --> M
    M --> W["System export destination / Sharesheet"]
    M --> N["Move to Trash"]
    N --> O["Trash"]
    O -- "Restore document" --> E
    O -- "Delete permanently" --> O

    E --> O
    E --> P["Settings & Privacy"]
    P --> Q["System device-lock settings"]
    P --> R["System browser"]
    P -- "Back up now" --> X["Encrypt archive on-device"]
    X --> Y["System Create Document"]
    P -- "Restore backup" --> T
    P -- "Erase all" --> C
```

### Navigation rules

- System Back returns to the previous logical state and never silently discards unsaved pages.
- Leaving Capture, Page Review, OCR, Text Review, or Suggested Title with unsaved work requires a consequence-specific choice and must not silently lose captured pages or reviewed text.
- Tapping the app's primary Scan action never opens a menu first.
- Search occurs within the Library, preserving context.
- Authentication failure reveals no Library thumbnail, title, OCR snippet, or page content.
- Deep links into document content are not supported in v1.

## 10. User Flows

### UF-01 — First launch and first document

**Goal:** Create a searchable digital document without an account.

1. User launches Patram.
2. Welcome & Privacy states the 13+ audience and explains Local Only, optional Encrypted Backup, loss risk, OCR fallibility, and export/backup boundaries.
3. User confirms or changes English/Hindi.
4. User keeps the preselected **Local Only** strategy or selects **Encrypted Backup (future-ready)** and completes user-controlled archive setup. Restore is also available for a returning user on a fresh installation.
5. User accepts or disables the recommended device-authentication lock, if available.
6. Empty Library presents one primary action: **Scan document**.
7. User starts capture; camera access is requested only if required.
8. User captures 1–25 pages and reviews boundaries, orientation, order, and visual treatment.
9. User continues; Patram performs on-device OCR before save.
10. Patram shows each page image with its editable recognized text. The user reviews or corrects every page.
11. After text review, Patram suggests an editable title from the final reviewed text or local date/time.
12. User approves or replaces the title and selects Save.
13. Patram atomically stores the page images, final reviewed text, and approved title, then builds the local index.
14. Viewer opens only after the valid saved document exists.
15. Back returns to Library, where the document is immediately searchable.

**Failure and recovery:**

- Camera denied: explain why scanning needs access and provide Retry; do not loop the system prompt.
- Poor image: warn and offer Retake or Keep.
- OCR failure: show an empty editable text state for the affected page with Retry and manual entry; do not silently save unreviewed output.
- Low storage: do not start or finalize an unsafe save; preserve review state when possible.
- Process interruption: restore captured pages and completed text edits as a recoverable draft, or restore a valid saved document; never create a corrupt Library item.

### UF-02 — Find a document by remembered text

**Goal:** Retrieve a document without remembering its title or location.

1. User opens Library.
2. User selects the visible search field.
3. User enters at least three characters from remembered printed text.
4. Results update within the performance budget.
5. Each result shows title, matched snippet, and page number.
6. User selects a result.
7. Viewer opens at the matched page.

**Failure and recovery:**

- No result: explain that search uses the title and text approved before save; offer title-search guidance without implying the document is absent.
- Unsupported handwriting: explain the current printed-text limitation in plain language.

### UF-03 — Export a searchable PDF

**Goal:** Take a usable copy out of Patram without lock-in.

1. User opens a document.
2. User selects Export.
3. On first use, Patram explains that external copies are outside Patram's protection and deletion control.
4. Patram generates a searchable PDF on-device from the page images and final reviewed text and shows progress.
5. Android's system destination or Sharesheet opens.
6. User chooses a destination or cancels.
7. Patram reports only its own export outcome, not an unverified remote upload outcome.

**Failure and recovery:**

- Destination cancelled: document remains unchanged.
- Export generation fails: show a stable error and Retry; do not leave a partial destination file when the platform permits cleanup.
- Pages whose reviewed text is empty export as image-only pages; Patram explains the limitation before export.

### UF-04 — Delete, restore, or permanently remove a document

**Goal:** Exercise control without making an accidental deletion irreversible.

1. User selects Delete from the viewer.
2. Patram states that the item will move to Trash and be permanently removed after 30 days.
3. User confirms; document disappears from Library and search.
4. From Trash, user may restore it or delete it permanently.
5. Permanent deletion names what is removed and requires confirmation.
6. After completion, Patram shows no recoverable document reference.

### UF-05 — Unlock Patram

**Goal:** Access documents using existing device security.

1. User launches or returns after the one-minute lock threshold.
2. Document content and recent-app preview remain obscured.
3. Android requests biometric or device credential authentication.
4. Success opens the last safe destination or Library.
5. Failure or cancellation remains locked without revealing content.

### UF-06 — Work without connectivity

**Goal:** Complete the core loop in airplane mode.

1. User launches Patram with no connection.
2. Capture, page-image review, OCR, text review/editing, title approval, save, search, view, trash, restore, and PDF generation work normally.
3. Encrypted backup creation and restore work when the user selects a locally available Android document destination.
4. If the user chooses a remote export or backup destination, Patram hands off the file through the system provider and does not claim that the provider transfer completed.
5. No “go online” message appears for a Patram-owned core function.

### UF-07 — Erase all Patram data

**Goal:** Remove the complete local collection with informed intent.

1. User opens Settings & Privacy.
2. User selects Erase all Patram documents and data.
3. Patram lists active documents, Trash, reviewed text, thumbnails, settings, and local keys as affected.
4. User authenticates when system authentication is available.
5. User provides final explicit confirmation.
6. Patram removes local data and returns to first-run state.
7. Patram reminds the user that exported copies and encrypted backup archives outside Patram are unaffected.

### UF-08 — Create or restore an encrypted backup

**Goal:** Preserve or recover the complete collection without a Patram account, Patram cloud, or Internet permission.

**Create/update:**

1. User selects Encrypted Backup during onboarding or from Settings.
2. Patram explains manual backup, destination-provider independence, passphrase loss, and stale-backup risk.
3. User creates and confirms a recovery passphrase.
4. User selects a destination through Android's system Create Document surface.
5. Patram encrypts and integrity-protects the versioned archive on-device.
6. Patram hands the archive to the selected system destination and records only local backup status and time.
7. After later collection changes, Settings shows **Changes not backed up** until the user runs Back up now again.

**Restore:**

1. User selects Restore encrypted backup from first-run or Settings.
2. Android's system Open Document surface returns the selected archive to Patram.
3. User enters the recovery passphrase.
4. Patram authenticates the archive, checks version and capacity, and stages the complete restore without changing current data.
5. Patram shows the consequence and requests explicit confirmation.
6. On success, Patram atomically replaces the local collection and rebuilds its validated indexes.

**Failure and recovery:**

- Wrong passphrase, tampered archive, unsupported future version, insufficient storage, destination failure, cancellation, or process interruption leaves the current collection unchanged.
- Patram cannot recover a forgotten recovery passphrase.
- A remote provider's transfer or availability is outside Patram's completion claim.

## 11. Acceptance Criteria

All criteria are release-blocking unless explicitly marked as a monitored post-launch target.

| ID | Given | When | Then |
|---|---|---|---|
| AC-01 | A fresh installation in airplane mode | The user launches Patram | First-run can be completed without sign-in, network, or runtime model download. |
| AC-02 | A first-time user | First-run appears | The 13+ audience, Local Only default, Encrypted Backup option, no Patram cloud, loss risk, export/backup boundaries, and OCR fallibility are stated in English and Hindi. |
| AC-03 | No camera access has been requested | The user has not started scanning | Patram does not request camera permission. |
| AC-04 | Camera access is denied | The user attempts to scan | Patram remains usable, explains the consequence without blame, and does not repeatedly force the system prompt. |
| AC-05 | A supported device in airplane mode | The user scans between 1 and 25 pages | Every page reaches Page Review in the captured order without network use. |
| AC-06 | A captured page | The user reviews it | Crop, rotate, retake, remove, Original/Enhanced, and reorder where applicable produce a visible preview before save. |
| AC-07 | Page Review contains unsaved work | The user navigates away | Patram asks whether to keep working or discard; discard removes temporary captures. |
| AC-08 | A clear printed Latin or Devanagari page has passed page-image review | The user continues | On-device OCR completes before save, remains associated with the correct page, and opens Text Review within the maximum-document budget. |
| AC-09 | OCR fails or times out on a page | Text Review opens | The page image remains present, the failure is visible, no text is invented, and Retry plus editable manual entry are available. |
| AC-10 | OCR returns text for one or more pages | The user reaches Text Review | Every page shows its image with editable recognized text, and the final stored/searchable text exactly reflects the user's reviewed version. |
| AC-11 | Text Review is complete | The title step appears | Patram suggests from the final reviewed text when suitable, otherwise uses local date/time; the user can replace it before Save. |
| AC-12 | OCR, text review, title approval, or save is interrupted by process death or low storage | The app restarts | The user sees either a recoverable draft preserving captured pages and completed edits or a valid saved document, never a corrupt normal entry. |
| AC-13 | A collection contains benchmark documents | The user searches a supported term of at least three characters | Matching approved-title/final-reviewed-text results appear within budget with page number and snippet. |
| AC-14 | A user opens a search result | Viewer loads | It opens the correct document at the matched page. |
| AC-15 | A draft has OCR output that has not completed Text Review and title approval | The user opens Library or searches | The draft is not presented or indexed as a saved searchable document. |
| AC-16 | A 25-page document exists | The user opens and navigates it | First page is readable within budget; zoom and page navigation remain responsive. |
| AC-17 | A document contains edited reviewed text and pages with intentionally empty text | The user exports | A valid PDF contains the final reviewed searchable text where present, image-only content where empty, logical text reading order, and original page order. |
| AC-18 | The user exports for the first time | Before system handoff | Patram states that external copies are outside Patram's protection and deletion control. |
| AC-19 | Export is cancelled or fails | The user returns | The local document is unchanged and temporary export material is cleaned up. |
| AC-20 | A user confirms Delete | The action completes | The document leaves Library/search, appears in Trash, and shows its purge date. |
| AC-21 | A trashed document has not expired | The user restores it | The document, title, OCR index, and page order return intact. |
| AC-22 | The user confirms permanent deletion | Deletion completes | Pages, reviewed text, title, thumbnail, index, and app references are removed; exported copies and external encrypted backups remain unaffected. |
| AC-23 | App lock is enabled | Patram returns after one minute in background | System authentication appears before any document content is revealed. |
| AC-24 | Authentication is cancelled or fails | Patram remains foreground | No title, thumbnail, OCR snippet, page image, or last-viewed content is visible. |
| AC-25 | Patram appears in Android recent apps | A document was previously open | The preview does not reveal document content. |
| AC-26 | No secure device credential exists | The user enables app lock | Patram explains the limitation and offers system setup; it does not create a Patram password or claim the app is locked. |
| AC-27 | A user selects Erase All | Before deletion | Patram authenticates where possible, names the consequence, and requires explicit final confirmation. |
| AC-28 | Erase All completes | Patram restarts | The app returns to first-run state with no active, trashed, indexed, backup-status, passphrase, or temporary document data; external exports and backup archives remain unaffected. |
| AC-29 | TalkBack and 200% font scaling are active | The user completes scan, save, search, export, and delete flows | All required controls are reachable, announced, understandable, and unclipped. |
| AC-30 | Hindi is selected | The user completes every core and error flow | All Patram-owned text is natural Hindi with correct layout; no missing production string silently falls back. |
| AC-31 | A release build and merged manifests are audited | The Play candidate is inspected and all core/backup flows run | `android.permission.INTERNET`, broad media, and all-files permissions are absent, and Patram's process initiates no network connection. |
| AC-32 | The candidate is uploaded to Play testing | Pre-review and policy checks run | Target API, AAB, signing, privacy policy, Data safety, 13+ target-age/Families declarations, content declarations, and store metadata pass without known blocking issue. |
| AC-33 | Release testing runs with the locked corpora on BD-1, BD-2, and BD-3 | Core and maximum-size flows execute under NFR-04 conditions | Crash, ANR, OCR, search, performance, battery, memory, storage, permission, backup, and data-integrity targets are reproducibly met. |
| AC-34 | The public listing is reviewed against the build | Claims and screenshots are compared | Every claim is demonstrable in v1 and limitations around scripts, handwriting, backup, and security are not concealed. |
| AC-35 | OCR text contains a planted error | A representative user reviews the page | The user can locate and correct the error before Save; no unreviewed original value remains in search or export. |
| AC-36 | OCR has completed but the Text Review stage has not been presented and explicitly accepted | The user attempts to reach title or Save | Patram returns to Text Review and does not save or index the document; individual pages may be accepted together when failures and low-confidence pages are visibly identified. |
| AC-37 | Local Only is preselected | The user completes onboarding without changing it | No archive, destination grant, passphrase, cloud connection, or repeated backup prompt is created. |
| AC-38 | The user selects Encrypted Backup | Setup completes | A versioned authenticated encrypted archive is produced on-device through Android's system destination with no Patram network permission or account. |
| AC-39 | A valid encrypted backup exists | The collection later changes | Settings shows **Changes not backed up** until Back up now succeeds. |
| AC-40 | A current encrypted backup is selected on a fresh installation | The correct passphrase is entered and restore is confirmed | Active documents, Trash, pages, reviewed text, titles, and expected metadata match PATRAM-BACKUP-100-v1 and search is rebuilt correctly. |
| AC-41 | The archive is corrupt, tampered, unsupported, incomplete, paired with a wrong passphrase, or too large for available storage | Restore is attempted | Restore fails without changing or partially merging the current collection. |
| AC-42 | A 25-page Latin, Devanagari, or mixed document is processed on BD-1 | The complete OCR-to-save and export flows run | Every maximum-document budget, cancellation response, memory ceiling, battery ceiling, and thermal/ANR guardrail passes. |
| AC-43 | Each versioned OCR corpus and query set is verified | Accuracy and retrieval are scored | Corpus hashes match, the locked partition was not used for tuning, dual-review ground truth is present, and the published v1 thresholds are met. |

## 12. Risks

| Risk | Likelihood | Impact | Mitigation / decision |
|---|---|---|---|
| “Any physical document” creates an impossible expectation | High | High | Public language must scope v1 to common printed documents, 1–25 pages, and supported scripts. Never market perfection or legal equivalence. |
| OCR performs poorly on real Indian documents, mixed scripts, stamps, tables, glare, or low-end cameras | High | High | Build a representative benchmark early; warn before save; preserve image as truth; allow retry; treat handwriting and structured extraction as out of scope. |
| A Local Only user loses the device, clears storage, or uninstalls before exporting or backing up | Medium–High | High | Keep Local Only as an informed default, make the loss boundary explicit, provide optional encrypted backup and ordinary export, and never imply that local storage is itself a backup. |
| User believes Encrypted Backup is automatic or current when it is stale | Medium | High | Label v1 backup as manual, show Not created / Current / Changes not backed up, record last success, and never claim provider transfer completion. |
| Recovery passphrase is forgotten or archive is corrupt | Medium | High | Explain irrecoverability before setup, require confirmation, use authenticated versioned archives, validate before replacement, test tamper/wrong-passphrase behavior, and keep existing local data unchanged on failure. |
| Users equate local storage with absolute security | Medium | High | Use precise claims, app lock, encryption, privacy shielding, threat review, and clear export boundary. Never claim forensic erase or perfect security. |
| Encryption or storage failure causes document loss | Low–Medium | Critical | Atomic saves, migration tests, key lifecycle tests, recovery-state design, low-storage tests, and no production release with unresolved high-severity data-integrity risk. |
| On-device OCR and image processing are too slow or memory-heavy on target phones | Medium | High | Enforce budgets on lower-mid hardware, process incrementally, cap documents at 25 pages, and reduce scope before raising the device floor. |
| Supporting Hindi superficially damages trust | Medium | High | Human language review, mixed-script testing, typography/font-scaling QA, and release-blocking translation completeness. |
| PDF search layer is misaligned or incompatible across viewers | Medium | Medium–High | Maintain export interoperability corpus across common viewers; image remains authoritative; fail visibly rather than output invalid PDFs. |
| Exported copies leak through another app or cloud destination | Medium | High | Use explicit system handoff, explain boundary before first export, minimize grants, and never claim control after export. |
| Trash retention conflicts with a user's expectation of immediate deletion | Medium | Medium | State 30-day behavior at delete, show purge date, and provide Delete now / Empty Trash. |
| Lack of production analytics makes learning slower | High | Medium | Use closed-beta observation, consented non-content event research, Play aggregate acquisition/vitals, support signals, and user interviews. Do not trade document privacy for easier measurement. |
| Competitors already offer scanning and OCR | High | High | Compete on the complete local-control and retrieval promise, not feature count. Validate delayed retrieval and trust; stop if users do not value the distinction. |
| Free launch delays monetization evidence | Medium | Medium–High | Keep server cost near zero, measure repeated value and willingness to pay in research, and test an honest paid proposition only after retention is proven. |
| Third-party scanner/OCR dependency changes, fails, collects data, or requires a download | Medium | High | Dependency due diligence, offline first-use test, version pinning, replacement plan, and no vendor behavior inconsistent with the Data safety declaration. |
| Play policy, target-age/Families obligations, or target API requirements change before submission | Medium | High | Re-run policy review before each test and production submission; declare 13–15, 16–17, and 18+ accurately; target API 36 now; keep permissions minimal; reserve launch time for review. |
| New personal developer account cannot access production on schedule | Depends on account | High | Confirm account type immediately; if applicable, recruit 12 qualified testers and start the required continuous 14-day closed test early. |
| Users treat scans as certified copies or originals | Medium | High | Store listing and onboarding must avoid archival, evidentiary, authenticity, or legal-validity claims. |
| Device without secure lock leaves documents exposed | Medium | High | Recommend device lock, explain limitation honestly, obscure recents, and avoid fake in-app PIN security in MVP. |

### Highest-risk assumptions to validate before full build commitment

1. People value local control enough to choose Patram over familiar scanners or camera photos.
2. Delayed content retrieval is frequent enough to create repeat value.
3. Printed Latin and Devanagari OCR is reliable on representative real-world documents and lower-mid devices.
4. Local Only and optional manual Encrypted Backup are understandable, and users can accurately distinguish local storage, backup freshness, system-provider transfer, and recovery.
5. English and Hindi are the right initial interface scope.

## 13. Out of Scope

The following are explicitly excluded from PRD v1.1. They must not enter the MVP through “small” additions, hidden infrastructure, or store promises.

### Accounts, cloud, and collaboration

- Patram accounts, sign-in, identity profiles, or account recovery;
- Patram-hosted cloud storage, cloud OCR, synchronization, or automatic/background backup;
- web or desktop access;
- cross-device continuity;
- shared folders, shared links, team spaces, comments, roles, permissions, or audit trails; and
- email ingestion or remote scanning.

### Additional input and document management

- gallery/photo import;
- existing PDF import;
- bulk scanning or camera-roll ingestion;
- documents longer than 25 pages;
- post-save page insertion, replacement, merge, split, or reorder;
- folders, tags, favorites, custom sorting, filters, saved searches, or duplicate detection;
- image-only, plain-text, office-format, or batch document export other than the defined encrypted collection backup; and
- printing, faxing, or direct email integration.

### Editing and document workflows

- annotations, highlighting, drawing, stamps, watermarks, or signatures;
- form filling or text replacement;
- redaction or sensitive-field masking;
- compression controls or advanced filters;
- authenticity verification, certification, notarization, or legal-grade archival claims; and
- document expiry, reminders, or workflow automation.

### Advanced recognition and AI

- handwriting recognition;
- automatic document classification;
- field extraction for receipts, invoices, identities, health, tax, or financial documents;
- generative summaries;
- question answering or chat with documents;
- semantic or vector search;
- translation;
- automatic rewriting or correction of document text;
- face, signature, identity, or fraud recognition; and
- any use of private documents for shared-model training.

### Platforms and business model

- iOS, web, desktop, tablets as a separately optimized experience, foldable-specific UX, ChromeOS, Wear OS, TV, Automotive, or XR;
- advertisements, sponsored placement, affiliate links, subscriptions, in-app purchases, paywalls, trials, referral programs, or rating prompts;
- enterprise administration, MDM, SSO, regulated retention, compliance certifications, or service-level agreements; and
- third-party public API or developer platform.

## 14. Post-MVP Roadmap

This roadmap is a set of evidence-gated candidates, not a promise. Nothing begins merely because v1 has shipped. Reliability, security, accessibility, and OCR quality take priority over expansion.

### Gate 1 — Prove the core loop

Required evidence:

- delayed successful retrieval ≥ 70%;
- clear demand for repeated use;
- stability, data-integrity, privacy, and OCR targets met; and
- users understand the local-only tradeoff.

If this gate fails, Patram improves or narrows the core. It does not add AI or cloud features to hide weak retrieval value.

### Candidate Release 1.1 — Input and correction

Priority candidates:

1. import through Android Photo Picker and system PDF picker without broad permissions;
2. post-save correction of reviewed text and explicit OCR reprocessing; and
3. additional supported scripts and interface languages, only with native-quality review.

Why these come first: they address the remaining limitations around existing digital material, corrections after save, and language reach without changing Patram's identity.

### Candidate Release 1.2 — Retrieval at larger personal scale

Consider only when real collections make the Library difficult to use:

- lightweight organization such as folders or tags;
- filters by date or recognition state;
- safe batch export;
- post-save page correction; and
- duplicate awareness.

Evidence required: users with real collections must demonstrate that search and newest-first ordering are no longer sufficient.

### Candidate Release 2 — Optional encrypted continuity

Consider optional end-to-end encrypted sync or cross-device recovery only after:

- the local product is dependable;
- key loss and recovery can be explained honestly;
- Patram can operate the service sustainably;
- server compromise does not expose document content; and
- users explicitly ask for continuity enough to justify the security and maintenance burden.

Cloud storage must remain optional. It must not become the hidden price of basic usefulness.

### Candidate intelligent assistance

Summaries, structured extraction, semantic search, and document questions remain research candidates, not scheduled commitments. Any candidate must:

- solve a demonstrated problem better than ordinary search;
- identify AI involvement;
- preserve the source document as authority;
- expose uncertainty and allow correction;
- avoid shared-model training on private content by default;
- offer a clear processing and retention explanation; and
- justify privacy, accuracy, latency, battery, storage, environmental, and financial cost.

### Monetization gate

Patram may test a paid proposition only after users demonstrate repeated value and understand what remains theirs. Monetization must:

- charge for real, clearly described value;
- preserve access to existing user documents and export;
- contain no advertising or sale of personal data;
- avoid forced continuity, hidden renewal, or obstructive cancellation; and
- remain economically viable without weakening local control.

### Roadmap stopping rule

If a roadmap item makes Patram harder to understand, less private by default, less dependable, or dependent on a business model that benefits from user confusion, it does not ship—even if competitors offer it.

---

## Launch Readiness Decision

The MVP is ready for public Google Play submission only when:

- all P0 functional requirements and acceptance criteria pass;
- every stated performance, offline, accessibility, privacy, security, and data-integrity release gate passes;
- the frozen Constitution and Product Principles review finds no unresolved violation;
- the Play listing makes no claim broader than the tested product;
- Data safety and privacy disclosures match the exact release build and all SDK behavior;
- closed testing demonstrates the core retrieval outcome with representative users and devices; and
- product, engineering, design, security, and QA owners can each explain why no remaining known issue creates disproportionate risk for the user.

**Patram v1 succeeds by completing one promise with unusual integrity—not by appearing complete.**

---

## PRD v1.1 Change Record

**PRD Version:** 1.1

**Summary of Changes:**

- Made OCR text reviewable and editable before save.
- Fixed the canonical save flow as Scan → OCR → Review/Edit Text → Suggested Title → Save.
- Added optional user-controlled encrypted backup and restore through Android system document surfaces, with Local Only remaining the default and no Patram cloud architecture.
- Defined the Google Play target audience as ages 13 and above.
- Prohibited `android.permission.INTERNET` in every Play release manifest.
- Added end-to-end performance, battery, memory, cancellation, backup, and export budgets for the 25-page maximum document and 100-document MVP benchmark collection.
- Defined three physical benchmark devices and five versioned OCR, retrieval, performance, and backup datasets with reproducible scoring rules.
- Removed the 1,000-document / 5,000-page MVP scalability requirement.
- Left enterprise encryption-key lifecycle, new AI capabilities, automatic cloud architecture, and all other non-MVP features deferred.

**Approval Status:** PRD v1.1 APPROVED FOR ARCHITECTURE.
