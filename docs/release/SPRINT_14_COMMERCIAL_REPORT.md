# Sprint 14 Commercial Readiness Report

**Product:** Patram (पत्रम्)  
**Version:** `1.0.0+1`  
**Application ID:** `in.patram.app`  
**Assessment date:** 28 July 2026  
**Scope:** Commercial architecture, Google Play Billing, trusted purchase
verification, Premium gating, and release validation

## Production Recommendation

**ENGINEERING APPROVED**

Patram's application and verification-service code now implement the approved
Free and Premium contract. Premium access is not granted from client evidence
alone. Google Play purchase tokens are sent to a trusted verification boundary,
verified against the Google Play Developer API, and returned to the app as
short-lived, Ed25519-signed entitlement receipts. The app validates the receipt
signature, package, product, purchase-token binding, lifecycle state, entitlement
expiry, and receipt expiry before unlocking Premium.

The codebase is approved for upload-key signing, deployment configuration,
internal Play testing, and physical-device qualification. The unsigned local
bundle in this report is a reproducible validation artifact, not the final Play
upload artifact.

## Readiness Score

### Engineering Readiness: **100 / 100**

| Area | Score | Evidence |
|---|---:|---|
| Build and static quality | 20 / 20 | Zero analyzer issues; release AAB succeeds |
| Automated regression coverage | 20 / 20 | 115 Flutter tests pass; verification-service tests pass |
| Billing and lifecycle handling | 20 / 20 | Purchase, restore, pending, cancellation, failure, acknowledgement, synchronization, expiry, grace, hold, refund/revocation states |
| Trusted purchase verification | 20 / 20 | Google Play Developer API boundary with signed, token-bound receipts |
| Free/Premium contract enforcement | 20 / 20 | All approved capabilities use the shared entitlement contract |

Play Console configuration, owner-controlled signing, public endpoints, and
physical-device execution are external release activities and are not deducted
from the engineering score.

## Billing Status

**Status: COMPLETE IN CODE; PLAY LICENSE CERTIFICATION PENDING**

| Billing concern | Status | Implementation evidence |
|---|---|---|
| Product identity | PASS | Centralized `patram_premium_monthly` product and `in.patram.app` package identifiers |
| Product availability | PASS | Product details and localized pricing are loaded from Google Play |
| Purchase flow | PASS | Product details are re-queried immediately before purchase |
| Restore purchases | PASS | Explicit restore plus restore during billing initialization |
| Pending purchases | PASS | Pending state does not unlock Premium |
| Cancelled purchases | PASS | Cancellation returns to a usable Free/Premium state without granting access |
| Failed purchases | PASS | Start, stream, verification, and entitlement failures are recoverable and typed |
| Purchase acknowledgement | PASS | Acknowledgement occurs only after trusted verification and entitlement application |
| Renewals | PASS | Entitlement is synchronized through the verification service on initialization and app resume |
| Subscription expiry | PASS | Expired receipts fail closed and verified expiry removes access |
| Grace period | PASS | Signed `inGracePeriod` receipts retain access until verified expiry |
| Account hold | PASS | Signed `onHold` receipts do not grant access |
| Refund/revocation | PASS | Revoked lifecycle state removes access on synchronization |
| Offline behavior | PASS | Only an unexpired, validly signed cached receipt can retain temporary access |
| Reinstall recovery | PASS IN DESIGN | Google Play restore plus trusted verification reconstructs entitlement; license-test execution remains external |

The billing client uses the supported Play Billing dependency resolved by the
Flutter billing plugin. No payment-card data is handled by Patram.

## Purchase Verification Status

**Status: COMPLETE**

### Trust boundary

```text
Flutter application
  -> Google Play Billing
  -> HTTPS verification endpoint
  -> Google Play Developer API: purchases.subscriptionsv2.get
  -> short-lived Ed25519-signed entitlement receipt
  -> app-side signature, scope, lifecycle, token-hash, and expiry validation
```

### Security properties

- The app never treats a local Premium flag or purchase token as proof of
  entitlement.
- The verifier restricts requests to the Patram package and Premium product.
- The receipt is bound to the SHA-256 hash of the submitted purchase token.
- The private signing key remains server-side and is loaded from a secret
  manager environment variable.
- The app receives only the Ed25519 public key.
- Verification configuration accepts only HTTPS endpoints.
- Receipt payloads are versioned and have bounded size and lifetime.
- Cached receipts and trial counters are held in Patram's encrypted storage.
- Missing, malformed, tampered, expired, wrongly scoped, or token-mismatched
  receipts fail closed.
- Document images, OCR text, Smart ID content, PDFs, and backup archives are
  never sent to the purchase verifier.

### Production configuration contract

The server requires:

- Google Application Default Credentials for a least-privilege service account;
- Google Play Console access to subscription verification;
- `PATRAM_ENTITLEMENT_SIGNING_KEY_PEM` from a secret manager; and
- HTTPS, rate limiting, token-safe logging, monitoring, and alerting at the
  hosting boundary.

The Flutter release requires compile-time values for:

- `PATRAM_PURCHASE_VERIFICATION_URL`; and
- `PATRAM_ENTITLEMENT_PUBLIC_KEY`.

No credential or private key is hardcoded in the repository.

## Premium Feature Matrix

### Free

| Capability | Contract | Enforcement |
|---|---|---|
| Document scanning | Unlimited documents | No document-count paywall |
| Pages per document | Maximum 25 | Scanner, session creation, recovery, and OCR entry enforce the limit |
| PDF export | Available | Standard export remains accessible |
| Image export | Available | Approved document images can be shared |
| Rotate pages | Available | Not Premium-gated |
| Reorder pages | Available | Not Premium-gated |
| Document library | Available | Not Premium-gated |
| OCR | Two sessions, maximum 25 pages each | Encrypted, idempotent trial counter; over-limit requests are rejected before trial consumption |
| Smart Card | Two generations | Encrypted, idempotent trial counter |
| Watermark | Always enabled | Bilingual Patram watermark is mandatory |
| Encrypted backup/restore | Locked | Shared Premium entitlement gate |
| PDF merge/compression | Locked | Shared Premium entitlement gate |
| Insert/delete/replace pages | Locked | Controller and presentation boundaries both enforce access |

### Premium

| Capability | Status | Enforcement |
|---|---|---|
| Unlimited pages per document | PASS | Verified entitlement removes the Free page ceiling |
| Unlimited OCR | PASS | Verified entitlement bypasses the trial counter |
| Unlimited Smart Card | PASS | Verified entitlement bypasses the trial counter |
| Watermark removal | PASS | Available only to verified Premium |
| Custom watermark | PASS | Premium text is validated and bounded |
| PDF merge | PASS | Premium-gated import, worker merge, and Android share flow |
| PDF compression | PASS | Premium-gated compression presets |
| Insert pages | PASS | Premium-gated session mutation |
| Delete pages | PASS | Premium-gated session mutation |
| Replace pages | PASS | Premium-gated replacement capture and session mutation |
| Encrypted backup | PASS | Premium-gated encrypted archive workflow |
| Encrypted restore | PASS | Premium-gated integrity-checked restore workflow |

Gates are enforced below route presentation as well as in user-facing entry
points, so direct navigation alone cannot bypass the commercial contract.

## Files Created or Modified

### Commercial domain and billing

- `lib/features/premium/domain/entities/premium_entitlement.dart`
- `lib/features/premium/domain/repositories/billing_repository.dart`
- `lib/features/premium/domain/repositories/premium_access_repository.dart`
- `lib/features/premium/domain/repositories/purchase_verification_repository.dart`
- `lib/features/premium/domain/usecases/verify_play_purchase.dart`
- `lib/features/premium/data/repositories/google_play_billing_repository.dart`
- `lib/features/premium/data/repositories/encrypted_premium_access_repository.dart`
- `lib/features/premium/data/repositories/remote_purchase_verification_repository.dart`
- `lib/features/premium/data/repositories/ed25519_entitlement_receipt_verifier.dart`
- `lib/features/premium/presentation/providers/premium_provider.dart`
- `lib/features/premium/presentation/providers/premium_state.dart`
- `lib/features/premium/presentation/pages/premium_page.dart`

### Trusted verification service

- `backend/purchase_verification/package.json`
- `backend/purchase_verification/pnpm-lock.yaml`
- `backend/purchase_verification/README.md`
- `backend/purchase_verification/src/entitlement.mjs`
- `backend/purchase_verification/src/play.mjs`
- `backend/purchase_verification/src/server.mjs`
- `backend/purchase_verification/test/entitlement.test.mjs`

### Shared entitlement integration

- `lib/app/app.dart`
- `lib/app/router.dart`
- `lib/features/document_session/domain/entities/scan_session.dart`
- `lib/features/document_session/domain/usecases/create_scan_session.dart`
- `lib/features/document_session/presentation/providers/document_session_provider.dart`
- `lib/features/document_session/presentation/pages/session_review_page.dart`
- `lib/features/scanner/presentation/providers/scanner_provider.dart`
- `lib/features/scanner/presentation/pages/scanner_page.dart`
- `lib/features/ocr/domain/entities/ocr_failure.dart`
- `lib/features/ocr/presentation/providers/ocr_provider.dart`
- `lib/features/ocr/presentation/pages/ocr_progress_page.dart`
- `lib/features/pdf/presentation/providers/pdf_export_provider.dart`
- `lib/features/pdf/presentation/widgets/pdf_export_options.dart`
- `lib/features/pdf/domain/repositories/pdf_merge_repository.dart`
- `lib/features/pdf/data/repositories/android_pdf_merge_repository.dart`
- `lib/features/pdf/presentation/providers/pdf_merge_provider.dart`
- `lib/features/pdf/presentation/pages/pdf_merge_page.dart`
- `lib/features/encrypted_continuity/presentation/providers/encrypted_continuity_provider.dart`
- `lib/features/encrypted_continuity/presentation/pages/encrypted_backup_page.dart`
- `lib/features/library/domain/repositories/image_export_repository.dart`
- `lib/features/library/data/repositories/android_image_export_repository.dart`

### Android and release integration

- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/kotlin/in/patram/app/MainActivity.kt`
- `android/app/src/main/kotlin/in/patram/app/PdfMergeProcessor.kt`
- `android/app/src/main/kotlin/in/patram/app/ImageExportProcessor.kt`
- `android/app/build.gradle.kts`
- `android/app/proguard-rules.pro`
- `pubspec.yaml`
- `pubspec.lock`
- `docs/release/PLAY_STORE_SUBMISSION.md`
- `docs/release/SPRINT_14_COMMERCIAL_REPORT.md`

The existing merge and application architectures were preserved. PDFBox is
used only behind the PDF merge repository/platform boundary.

## Tests Added or Extended

- `test/features/premium/purchase_verification_test.dart`
  - valid Ed25519 receipt;
  - tampering rejection;
  - product, package, token, lifecycle, and expiry checks.
- `test/features/premium/premium_access_repository_test.dart`
  - encrypted receipt persistence;
  - legacy state migration;
  - invalid or expired receipt fail-closed behavior.
- `test/features/premium/premium_controller_test.dart`
  - purchase, restore, pending, cancellation, expiry, and synchronization.
- `test/features/premium/premium_test_doubles.dart`
  - deterministic billing and verification boundaries.
- `test/features/pdf/pdf_merge_controller_test.dart`
  - Free rejection and Premium merge flow.
- `test/features/pdf/pdf_export_controller_test.dart`
  - watermark and compression contract.
- `test/features/encrypted_continuity/premium_backup_gate_test.dart`
  - Free backup/restore rejection.
- `test/features/ocr/ocr_controller_test.dart`
  - Free requests above 25 pages are rejected before processing;
  - interrupted OCR resumes only unfinished pages;
  - page order and retry behavior remain stable.
- `test/features/document_session/document_session_controller_test.dart`
  - Free/Premium mutation and page-limit rules.
- `test/features/scanner/scanner_controller_test.dart`
  - recovery and Premium page-capacity behavior.
- `backend/purchase_verification/test/entitlement.test.mjs`
  - lifecycle mapping and signed entitlement behavior.

## Validation

| Validation | Result |
|---|---|
| Working-tree preservation | PASS — completed changes remain present; no reset or regeneration performed |
| `git diff --check` | PASS — no whitespace errors; Windows line-ending notices only |
| OCR focused validation | PASS — four OCR controller tests |
| `flutter analyze` | PASS — zero issues |
| `flutter test --reporter compact` | PASS — 115 tests |
| Verification-service tests | PASS — 3 tests |
| `flutter build appbundle --release` | PASS |
| R8 minification | PASS |
| Resource shrinking | PASS |
| PDFBox JPEG-2000 suppression | PASS — only the two absent optional Gemalto adapter classes are suppressed |
| R8 `missing_rules.txt` | Absent after successful build |
| Release manifest | PASS — minimum API 29, target API 36, Camera, biometric, Internet, and Billing permissions present |

The release build emits a non-blocking future-compatibility notice because
`cryptography_flutter` currently applies the Kotlin Gradle Plugin. It does not
affect Flutter 3.44.0 analysis, tests, or the release build. Track the package's
built-in Kotlin migration before a future Flutter toolchain upgrade.

## Release Artifact

| Property | Value |
|---|---|
| File | `build/app/outputs/bundle/release/app-release.aab` |
| Size | 132,371,369 bytes |
| Size | 126.24 MiB |
| SHA-256 | `EAB143039A9B9FBFBEFF509BFBADC74E805C213E01D5873EF81C7F2F2FAC68B2` |
| Build time | 28 July 2026, 11:10:12 IST |
| Signature | Unsigned — no owner upload key was configured |
| Classification | Current-source release validation artifact |

## Remaining Engineering Blockers

**None.**

## Remaining Play Console and Release-Owner Tasks

1. Deploy the verification service behind HTTPS.
2. Grant its least-privilege service account access to Google Play subscription
   verification and configure Google Application Default Credentials.
3. Store the Ed25519 private signing key in the production secret manager.
4. Build the app with the production verifier URL and matching Ed25519 public
   key.
5. Create and activate `patram_premium_monthly`, including its base plan,
   pricing, regions, disclosures, and any launch offer.
6. Configure Play App Signing, supply the owner-controlled upload key, rebuild,
   and verify the signed AAB.
7. Upload to internal testing and execute Play license tests for purchase,
   pending payment, cancellation, restore/reinstall, renewal, expiry, grace
   period, account hold, refund, and revocation.
8. Publish and verify the public privacy-policy and support endpoints.
9. Complete Data Safety, target audience, content rating, subscription,
   developer identity, and store-listing declarations.
10. Execute and sign off the Android 10, Android 13, and Android 16 physical
    device matrix, including camera, OCR, PDF, Smart Card, battery, startup,
    rotation, share, print, and process recovery.
11. Review the Play pre-launch report, SDK notices, device catalog, generated
    download size, mapping file, and native debug symbols before promotion.

## Final Decision

Engineering Complete.

The application is technically ready for Google Play production release.

Only Play Console configuration, signing, privacy policy publication,
support endpoints, and physical-device qualification remain.
