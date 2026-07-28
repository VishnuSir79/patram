# Sprint 12 Completion Report

**Product:** Patram (पत्रम्)  
**Release:** v1.0 Production Release Candidate engineering build  
**Report date:** 27 July 2026  
**Build target:** Android App Bundle, release mode  
**Decision:** Engineering implementation complete; public production release blocked

## Executive Summary

Sprint 12 completed the local engineering work for encrypted backup and restore, Patram branding, privacy and support surfaces, Free/Premium enforcement, and Google Play Billing client integration.

The final source passes static analysis and the complete automated test suite. A release App Bundle was generated successfully. It is an **unsigned validation artifact** and must not be uploaded as the official Play Store release.

Patram is not yet production-approved because server-authoritative purchase verification, Play Console configuration and license testing, upload signing, public policy/contact endpoints, and physical-device qualification remain incomplete. The requested Premium contract also contains benefits that conflict with frozen product limits or are not implemented; those benefits are not advertised in the app.

## Completed Work

### 1. Encrypted Backup and Restore

- Added a versioned Patram backup archive format with AES-256-GCM encryption.
- Added integrity and authentication verification for archive metadata and content.
- Added Argon2id passphrase-based key derivation for portable backup recovery.
- Added bounded archive parsing and version/KDF parameter validation.
- Added progress reporting, cancellation, cleanup of incomplete files, and retry-safe state.
- Added encrypted operation journaling for interruption detection and recovery.
- Added transactional restore staging so the existing Library is not changed unless verification and restore complete.
- Preserved original images and non-destructive document state.
- Added Android Storage Access Framework create/open flows without requesting broad storage access.
- Kept encrypted backup available to all users because recoverability and user data safety are core Patram guarantees.

The portable archive key is derived from the user's passphrase so a backup can survive reinstall or move to another device. Android Keystore protects local backup state and journals. The passphrase is never persisted and cannot be recovered by Patram.

### 2. Free and Premium Model

- Added encrypted local entitlement and usage-counter storage.
- Added idempotent OCR and Smart Card trial accounting.
- Enforced two free OCR sessions, up to the existing 25-page document limit.
- Enforced two free Smart Card generations.
- Added the required bilingual free PDF watermark:
  - `Scanned by Patram`
  - `पत्रम् द्वारा स्कैन किया गया`
- Premium removes the Patram watermark.
- Free PDF export uses the Medium compression preset.
- Premium enables Low, Medium, and High PDF compression controls.
- Added purchase, restore-purchase, entitlement-state, and upgrade flows.
- Added Google Play Billing through Flutter's first-party `in_app_purchase` interface and Android Billing Client 8.0.0.
- Added acknowledgement/completion handling for successful purchases.
- Added honest unavailable/error states when Play Billing or the configured product is unavailable.

The in-app subscription product identifier is:

`patram_premium_monthly`

### 3. Branding

- Replaced Flutter launcher imagery with repository-owned Patram branding.
- Added adaptive launcher icon support.
- Added Android themed/monochrome icon support.
- Added round and legacy launcher icon assets for supported densities.
- Added branded pre-Android-12 and Android 12+ splash screens, including dark-mode resources.
- Set the Android application name to `Patram (पत्रम्)`.
- Updated the in-app welcome presentation to use the Patram mark.

Formal brand-owner approval of the first repository-owned mark should be recorded before public release.

### 4. Privacy, About, and Support

- Added an in-app Privacy Policy screen.
- Added a public policy URL placeholder: `https://patram.app/privacy`.
- Added About Patram, version, licenses, open-source notices, and support-contact surfaces.
- Added support email placeholder: `support@patram.app`.
- Updated privacy onboarding to explain:
  - Local-only default storage.
  - No document upload by the app.
  - Optional encrypted backup.
  - The irrecoverability of a forgotten backup passphrase.
  - On-device OCR and editable OCR review.
  - 13+ target audience.
  - App-lock behavior.
- Kept the Android `INTERNET` permission absent. Privacy and support links open in external user-controlled applications.

### 5. Android Release Preparation

- Verified `minSdk` 29: Android 10.
- Verified `targetSdk` 36: Android 16.
- Verified the camera hardware declaration is optional.
- Verified camera and biometric permissions.
- Verified the Google Play Billing permission.
- Verified the merged release manifest does not contain the `INTERNET` permission.
- Preserved release shrinking and obfuscation.
- Generated R8 mapping and native debug-symbol artifacts.
- Added the Android 10, Android 13, and Android 16 qualification checklist.

## Validation Results

| Validation | Result |
|---|---|
| Dart formatting | Pass |
| `flutter analyze` | Pass — zero issues |
| `flutter test` | Pass — 102 tests |
| `flutter build appbundle --release` | Pass |
| R8/resource shrinking | Pass |
| CameraX dependency resolution | Pass |
| Merged manifest audit | Pass |
| Upload signing | Not configured |
| Physical-device qualification | Not run |

One non-blocking build warning remains: `cryptography_flutter` still applies the Kotlin Gradle Plugin in a form that a future Flutter release may stop accepting. This does not fail the current Flutter 3.44.0 build, but dependency migration must be tracked.

## Release Artifact

| Property | Value |
|---|---|
| File | `build/app/outputs/bundle/release/app-release.aab` |
| Size | 124,862,012 bytes |
| Size (MiB) | 119.08 MiB |
| SHA-256 | `EFE5E78C8581D97E7E72801F4BCD85E2FAD18693922CF670A9F5E04D7A8D15A1` |
| Signature | Unsigned |
| Status | Validation artifact only |

Related release outputs:

- R8 mapping: `build/app/outputs/mapping/release/mapping.txt`
- Native symbols: `build/app/outputs/native-debug-symbols/release/native-debug-symbols.zip`

## Tests Added or Extended

### Encrypted Continuity

- AES-256-GCM round-trip for images, OCR text, and metadata.
- Wrong-passphrase rejection.
- Tamper and integrity-failure rejection.
- Cancellation and partial-file cleanup.
- Interrupted-operation journal recovery.

### Premium and Billing

- Free OCR trial limits.
- Free Smart Card trial limits.
- Idempotent usage accounting.
- Premium entitlement behavior.
- Purchase and restore flows.
- Subscription-state handling.
- Client evidence validation.

### PDF

- Bilingual watermark enforcement for Free exports.
- Watermark removal for Premium.
- Free compression restriction.
- Premium compression selection.

Existing scanner, session, enhancement, OCR, OCR editor, PDF, Smart ID, Library, Settings, welcome, recovery, security, and widget tests continue to pass.

## Sprint 12 Files Created

### Encrypted Backup

- `lib/features/encrypted_continuity/domain/entities/backup_archive.dart`
- `lib/features/encrypted_continuity/domain/entities/backup_failure.dart`
- `lib/features/encrypted_continuity/domain/repositories/backup_archive_repository.dart`
- `lib/features/encrypted_continuity/domain/repositories/backup_collection_repository.dart`
- `lib/features/encrypted_continuity/domain/repositories/backup_document_repository.dart`
- `lib/features/encrypted_continuity/domain/repositories/backup_state_repository.dart`
- `lib/features/encrypted_continuity/domain/usecases/manage_encrypted_backup.dart`
- `lib/features/encrypted_continuity/data/repositories/android_backup_document_repository.dart`
- `lib/features/encrypted_continuity/data/repositories/encrypted_backup_state_repository.dart`
- `lib/features/encrypted_continuity/data/repositories/isolate_backup_archive_repository.dart`
- `lib/features/encrypted_continuity/presentation/pages/encrypted_backup_page.dart`
- `lib/features/encrypted_continuity/presentation/providers/encrypted_backup_provider.dart`
- `lib/features/encrypted_continuity/presentation/providers/encrypted_backup_state.dart`

### Premium and Billing

- `lib/features/premium/domain/entities/premium_access.dart`
- `lib/features/premium/domain/entities/premium_failure.dart`
- `lib/features/premium/domain/entities/premium_product.dart`
- `lib/features/premium/domain/entities/purchase_evidence.dart`
- `lib/features/premium/domain/repositories/premium_access_repository.dart`
- `lib/features/premium/domain/repositories/premium_billing_repository.dart`
- `lib/features/premium/domain/usecases/manage_premium_access.dart`
- `lib/features/premium/data/repositories/encrypted_premium_access_repository.dart`
- `lib/features/premium/data/repositories/google_play_billing_repository.dart`
- `lib/features/premium/presentation/pages/premium_page.dart`
- `lib/features/premium/presentation/providers/premium_provider.dart`
- `lib/features/premium/presentation/providers/premium_state.dart`

### Android and Branding

- `android/app/src/main/kotlin/in/patram/app/BackupDocumentProcessor.kt`
- `android/app/src/main/res/drawable/ic_launcher_foreground.xml`
- `android/app/src/main/res/drawable/ic_launcher_monochrome.xml`
- `android/app/src/main/res/drawable/patram_splash_mark.xml`
- `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`
- `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml`
- `android/app/src/main/res/mipmap-anydpi-v33/ic_launcher.xml`
- `android/app/src/main/res/mipmap-anydpi-v33/ic_launcher_round.xml`
- `android/app/src/main/res/values-v31/styles.xml`
- `android/app/src/main/res/values-night-v31/styles.xml`
- Round and legacy launcher PNGs under the Android density-specific `mipmap-*` directories.
- `assets/brand/patram_app_icon.svg`
- `assets/brand/patram_app_icon_round.svg`
- `assets/brand/patram_app_icon.png`

### Tests and Release Documentation

- `test/features/encrypted_continuity/backup_archive_repository_test.dart`
- `test/features/premium/premium_access_repository_test.dart`
- `test/features/premium/premium_controller_test.dart`
- `docs/release/SPRINT_12_ANDROID_QUALIFICATION_CHECKLIST.md`
- `docs/release/SPRINT_12_COMPLETION_REPORT.md`
- `docs/release/FINAL_PRODUCTION_READINESS_REPORT.md`

## Sprint 12 Files Modified

### Application and Navigation

- `lib/app/app.dart`
- `lib/app/router.dart`
- `lib/features/welcome/presentation/pages/privacy_onboarding_page.dart`
- `lib/features/welcome/presentation/pages/privacy_policy_page.dart`
- `lib/features/welcome/presentation/pages/welcome_page.dart`
- `lib/features/settings/presentation/pages/settings_page.dart`
- `lib/features/settings/presentation/pages/support_about_page.dart`
- `lib/features/settings/domain/entities/patram_contact.dart`

### Feature Integration

- Library persistence and backup collection integration under `lib/features/library/`.
- OCR entitlement, failure, state, controller, and progress-screen integration under `lib/features/ocr/`.
- Smart ID entitlement, failure, controller, and review-screen integration under `lib/features/smart_id/`.
- PDF watermark, compression, entitlement, export, and options integration under `lib/features/pdf/`.
- Scanner page-limit messaging in `lib/features/scanner/presentation/pages/scanner_page.dart`.

### Build and Platform

- `pubspec.yaml`
- `pubspec.lock`
- `android/app/build.gradle.kts`
- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/kotlin/in/patram/app/MainActivity.kt`
- Android splash, color, style, launcher, and adaptive-icon resources.

### Tests

- PDF export, options, and presentation tests under `test/features/pdf/`.
- OCR and Smart ID controller and presentation tests under their existing test directories.
- Application widget coverage in `test/widget_test.dart`.

The working tree contains earlier uncommitted Sprint work. This inventory identifies Sprint 12-attributable changes and does not claim that every current working-tree path originated in Sprint 12.

## Remaining P0 Blockers

1. **Server-authoritative purchase verification is missing.**  
   The client verifies local purchase evidence but cannot securely query Google Play subscription state or process renewals, expiry, refunds, revocations, chargebacks, and Real-time Developer Notifications. A trusted backend using the Google Play Developer API is required, or paid subscriptions must be removed from this release.

2. **Play Console billing is not configured or license-tested.**  
   `patram_premium_monthly` must be created, activated, priced, attached to a base plan/offer, and exercised through licensed test accounts across purchase, pending, cancellation, restore, reinstall, renewal, expiry, refund, and revocation.

3. **The requested Premium contract is not fully implementable under the frozen product limits.**  
   “Unlimited Pages” conflicts with the frozen 25-page performance and document-size limit. Custom watermark and Merge PDFs are not implemented. Insert/Delete/Replace are existing core document controls and were not removed from Free. Product documentation, Play listing, and pricing must match the actual entitlement set, or the frozen product documents must be deliberately revised before engineering expands scope.

4. **The release bundle is unsigned.**  
   The owner-controlled upload key must be configured, the release rebuilt, the signature verified, and the signed bundle hash recorded.

5. **Physical-device qualification is not complete.**  
   The Android 10, Android 13, and Android 16 checklist has not been executed. Camera, memory, battery, process recovery, share, print, backup interruption, billing, rotation, large text, and TalkBack evidence remain open.

6. **Public privacy and support endpoints are not operationally verified.**  
   `https://patram.app/privacy` and `support@patram.app` are placeholders. The policy must be publicly reachable and the mailbox monitored before Play submission. Play Console Data Safety, privacy-policy, target-audience, and subscription declarations must also be completed.

## Remaining P1 Risks

- Free-trial counters are device-local and can reset after uninstall or Erase All Data.
- `cryptography_flutter` has a future Flutter/Kotlin plugin compatibility warning.
- The 119.08 MiB bundle should be reviewed through Play's device-specific download-size report.
- Priority support is not operational and must not be marketed until staffed.
- Formal approval of the first Patram branding asset should be recorded.
- Independent security threat modeling, dependency vulnerability review, SBOM generation, and backup-format audit remain recommended.
- Performance, accessibility, and localized Hindi layout evidence still depend on the physical-device qualification gate.

## Production Decision

**NOT APPROVED FOR PUBLIC PRODUCTION RELEASE**

The codebase is analyzer-clean, all automated tests pass, and a release validation bundle builds successfully. The artifact is suitable for signing preparation and controlled internal qualification only. It is not the official Patram v1.0 Play Store Release Candidate until all P0 blockers above are closed and a signed bundle is rebuilt and re-verified.

