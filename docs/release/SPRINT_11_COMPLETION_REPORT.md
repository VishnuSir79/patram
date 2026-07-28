# Sprint 11 Completion Report

Audit date: 25 July 2026  
Candidate version: `1.0.0+1`  
Application ID: `in.patram.app`  
Engineering decision: **Sprint 11 implementation verified; public release remains blocked**

## Executive summary

Sprint 11 added authenticated encryption at rest, encrypted process-death
recovery, the requested missing MVP surfaces, and complete English/Hindi copy
for the capture-to-export workflow. The existing feature boundaries remain
intact: platform cryptography is behind one storage interface, recovery is
behind feature-owned repository interfaces, and widgets contain no persistence
or migration logic.

Static analysis is clean, all 90 automated tests pass, and the Android release
bundle builds successfully with R8 and resource shrinking.

The generated AAB is a verified **unsigned validation candidate**, not the
official Play Store artifact. Public release must remain blocked until the
remaining P0 items in this report are resolved.

## Completed work

### 1. Encryption at rest

- Added AES-256-GCM authenticated encryption for document images, OCR text,
  Smart ID state, library metadata, workflow metadata, and recovery records.
- The content-encryption key is generated and retained by Android Keystore
  under the versioned alias `patram_content_key_v1`.
- Encrypted payloads use a versioned envelope with a unique random nonce.
- Decrypted image files are materialized only in the application cache while
  required by an active workflow.
- Decrypted cache files and Flutter's decoded-image cache are cleared when the
  app is hidden or paused and again when the Android activity is destroyed.
- New captures are moved into encrypted storage after ingestion. The source
  plaintext file is removed only after the encrypted replacement is committed.
- Legacy Library and OCR Editor data is migrated before its plaintext source
  and write/backup sidecars are deleted.
- Invalid legacy OCR records are preserved only as encrypted quarantine data;
  the plaintext source is still removed.
- `FLAG_SECURE` remains active to prevent document content appearing in
  screenshots and Android Recents.
- Erase All Data deletes encrypted assets, records, decrypted cache files,
  legacy stores, app preferences, and the Keystore key.

Security boundary: an explicit user-directed PDF share or print handoff creates
a copy outside Patram's protection. Patram communicates this before export.

### 2. Process-death recovery

Encrypted, versioned recovery repositories now cover:

- active Scanner batches and in-progress crop review;
- Document Session page order, selection, non-destructive image state, and
  metadata;
- OCR source order, recognized text, confidence data, failures, and progress;
- PDF configuration, ordered sources, reviewed search text, metadata, and
  export progress;
- Smart ID type, front/back sides, crops, enhancements, rotations, layout, and
  composition state.

On restart, controllers restore their last safe checkpoint. OCR resumes only
unfinished pages, PDF restarts an interrupted export from approved inputs, and
Scanner and Smart ID return to the appropriate review state. Recovery records
are cleared after successful handoff or explicit cancellation.

### 3. Missing MVP surfaces

- Welcome screen and privacy onboarding.
- Trash with the frozen 30-day retention model.
- Restore and permanent delete.
- Multi-page document viewer with page navigation and reviewed OCR text.
- Erase All Data with explicit destructive confirmation.
- Support & About page with version, privacy, licenses, notices, and support
  guidance.

All new surfaces use Material 3, existing design tokens, Riverpod, repository
interfaces, and the existing navigation stack.

### 4. Localization

English and Hindi copy now covers Scanner, crop review, Session Review, image
enhancement, OCR progress/result, PDF configuration/export, Smart ID, Welcome,
privacy onboarding, Library, viewer, Trash, Settings, and Support & About.
Interactive controls and accessibility labels use the resolved app locale.

### 5. Branding

No approved Patram logo source asset exists in the workspace or frozen
reference material. The launcher artwork was therefore not fabricated or
replaced. This remains a P0 blocker.

## Files created

### Security and lifecycle

- `android/app/src/main/kotlin/in/patram/app/SecureStorageProcessor.kt`
- `lib/core/security/secure_storage.dart`
- `lib/app/secure_lifecycle_gate.dart`

### Recovery contracts and implementations

- `lib/features/scanner/domain/repositories/scanner_recovery_repository.dart`
- `lib/features/scanner/data/repositories/encrypted_scanner_recovery_repository.dart`
- `lib/features/document_session/domain/repositories/scan_session_recovery_repository.dart`
- `lib/features/document_session/data/repositories/encrypted_scan_session_recovery_repository.dart`
- `lib/features/ocr/domain/repositories/ocr_recovery_repository.dart`
- `lib/features/ocr/data/repositories/encrypted_ocr_recovery_repository.dart`
- `lib/features/pdf/domain/repositories/pdf_recovery_repository.dart`
- `lib/features/pdf/data/repositories/encrypted_pdf_recovery_repository.dart`
- `lib/features/smart_id/domain/repositories/smart_id_recovery_repository.dart`
- `lib/features/smart_id/data/repositories/encrypted_smart_id_recovery_repository.dart`

### Welcome and onboarding

- `lib/features/welcome/domain/repositories/onboarding_repository.dart`
- `lib/features/welcome/data/repositories/shared_preferences_onboarding_repository.dart`
- `lib/features/welcome/presentation/providers/onboarding_provider.dart`
- `lib/features/welcome/presentation/pages/welcome_page.dart`
- `lib/features/welcome/presentation/pages/privacy_onboarding_page.dart`

### Library completion

- `lib/features/library/domain/repositories/library_trash_repository.dart`
- `lib/features/library/presentation/providers/trash_provider.dart`
- `lib/features/library/presentation/pages/trash_page.dart`
- `lib/features/library/presentation/pages/document_viewer_page.dart`

### Settings completion

- `lib/features/settings/data/repositories/platform_erase_all_data_repository.dart`
- `lib/features/settings/presentation/pages/support_about_page.dart`

### Localization

- `lib/core/localization/patram_localizations.dart`

### Tests

- `test/core/security/secure_storage_test.dart`
- `test/features/recovery/encrypted_recovery_repositories_test.dart`
- `test/features/welcome/onboarding_pages_test.dart`
- `test/features/library/trash_and_viewer_test.dart`

## Files modified

### Android and application composition

- `android/app/src/main/kotlin/in/patram/app/MainActivity.kt`
- `lib/app/app.dart`
- `lib/app/router.dart`

### Encrypted persistence and recovery integration

- `lib/features/library/data/repositories/file_library_repository.dart`
- `lib/features/library/domain/entities/library_document.dart`
- `lib/features/library/domain/repositories/library_repository.dart`
- `lib/features/library/presentation/pages/library_page.dart`
- `lib/features/library/presentation/providers/library_provider.dart`
- `lib/features/ocr_editor/data/datasources/ocr_editor_file_data_source.dart`
- `lib/features/scanner/presentation/providers/scanner_provider.dart`
- `lib/features/document_session/presentation/providers/document_session_provider.dart`
- `lib/features/ocr/presentation/providers/ocr_provider.dart`
- `lib/features/pdf/presentation/providers/pdf_export_provider.dart`
- `lib/features/smart_id/presentation/providers/smart_id_provider.dart`
- `lib/features/settings/domain/repositories/settings_repositories.dart`
- `lib/features/settings/presentation/providers/settings_provider.dart`
- `lib/features/settings/presentation/pages/settings_page.dart`

### Localized capture-to-export presentation

- Scanner page, controls, crop editor, and detection overlay.
- Session Review page, thumbnail, and page-action widgets.
- Image Enhancement sheet, preview, and filter selector.
- OCR progress, success, result-summary, and progress-panel widgets.
- PDF export page, options, progress, and result widgets.
- Smart ID type, crop, review, preview, layout, side-preview, and enhancement
  widgets.

### Extended tests

- `test/features/scanner/scanner_controller_test.dart`
- `test/features/document_session/document_session_controller_test.dart`
- `test/features/ocr/ocr_controller_test.dart`
- `test/features/pdf/pdf_export_controller_test.dart`
- `test/features/smart_id/smart_id_controller_test.dart`
- `test/features/settings/settings_controller_and_page_test.dart`
- `test/widget_test.dart`

## Tests added or extended

Coverage added for:

- secure record/asset isolation, deletion, and unsafe identity rejection;
- encrypted Scanner, Document Session, OCR, PDF, and Smart ID recovery
  round-trips;
- controller restoration and automatic continuation after process death;
- Welcome and privacy-onboarding navigation;
- Trash restore and permanent deletion;
- multi-page viewer page navigation and reviewed OCR display;
- Erase All Data behavior;
- Support & About access.

Result: **90 tests passed; 0 failed.**

Native Android Keystore behavior is compiled into the release artifact. Final
security acceptance still requires instrumented migration and lifecycle tests
on supported physical Android devices.

## Verification

| Gate | Result |
|---|---|
| `flutter analyze` | PASS — no issues found |
| `flutter test` | PASS — 90 tests |
| `flutter build appbundle --release` | PASS — R8/resource shrinking completed |
| Android Keystore implementation | PASS — release compilation |
| Upload signing | NOT CONFIGURED |
| Official launcher branding | NOT CONFIGURED |
| Physical-device qualification | NOT RUN |

Release candidate:

- Path: `build/app/outputs/bundle/release/app-release.aab`
- Size: 123,065,448 bytes (117.4 MB reported by Flutter)
- SHA-256:
  `5B719965B3F7C133EEA55A30AFF63B6CF27D2039DC88E08F6FA1EE92728ECFE5`
- Signing state: unsigned

## Remaining P0 blockers

1. **Encrypted backup, restore, and backup status are still absent.** The
   frozen PRD v1.1 defines these as MVP requirements. They were present in the
   Sprint 10 P0 list but omitted from Sprint 11's explicit implementation list,
   so no unapproved backup surface or archive protocol was introduced.
2. **Official launcher branding is unavailable.** Supply the approved Patram
   foreground artwork, adaptive-icon background treatment, monochrome icon,
   and brand approval before replacing the Flutter launcher resources.
3. **Physical-device release qualification has not been completed.** Camera,
   OCR corpora, process-death migration, Android 14–16, TalkBack, large text,
   startup, memory, 25-page PDF, cancellation, battery, thermal, low-memory,
   low-storage, share, and print gates must pass on BD-1, BD-2, and BD-3.
4. **No public privacy-policy URL or public support contact is configured.**
   These require release-owner content and Play Console configuration in
   addition to the in-app explanatory pages.
5. **The AAB is unsigned.** The release owner must provision and protect the
   upload key, configure all four signing values, rebuild, and preserve the
   signed artifact and mapping file.

## Remaining P1 blockers

1. Gallery import remains shipped despite the frozen MVP scope discrepancy.
2. The Library's synchronous in-memory OCR search has not passed the fixed
   100-document/500-page benchmark.
3. No independent threat-model review, dependency inventory, SBOM, or
   vulnerability scan is recorded.
4. The x86_64 delivery estimate remains above Patram's internal 40 MiB target;
   Play Console delivery-size measurement is still required.

## Release decision

Sprint 11's implemented engineering changes are analyzer-clean, test-clean,
and release-build-clean. The current AAB is suitable for internal validation
only.

**Patram is not yet approved for public Play Store submission.**
