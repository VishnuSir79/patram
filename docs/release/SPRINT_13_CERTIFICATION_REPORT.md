# Sprint 13 Play Store Certification Report

**Product:** Patram (पत्रम्)  
**Version:** `1.0.0+1`  
**Application ID:** `in.patram.app`  
**Certification date:** 27 July 2026  
**Assessment scope:** Existing Flutter/Android release candidate only  
**Application code changes in Sprint 13:** None

## Production Decision

**NOT YET CERTIFIED FOR GOOGLE PLAY PRODUCTION**

The Flutter and Android release build is stable, analyzer-clean, fully passing its automated suite, and correctly packaged as a release App Bundle. However, application engineering cannot be declared complete against the stated final business rules:

1. subscription entitlements are granted from client-side purchase evidence without authoritative Google Play Developer API verification or lifecycle reconciliation; and
2. the final Premium contract names benefits that the current implementation either does not provide or deliberately provides to Free users.

Play Console setup, signing, and physical-device execution are separate external certification tasks and are not deducted from the engineering-readiness score.

The requested statement:

> Engineering Complete.  
> Remaining tasks require Google Play Console configuration or physical-device validation rather than application development.

cannot truthfully be issued while the two application/contract blockers above remain.

## Readiness Score

### Codebase Readiness: **84 / 100**

| Engineering area | Score | Maximum | Evidence |
|---|---:|---:|---|
| Build and static quality | 20 | 20 | Zero analyzer issues; release build succeeds |
| Automated regression suite | 20 | 20 | 102 tests pass |
| Android release configuration | 20 | 20 | API 29–36, shrinking, manifest and branding verified |
| Billing client integration | 14 | 20 | Purchase/restore/pending/cancel/error/acknowledgement implemented; authoritative verification absent |
| Premium contract alignment | 10 | 20 | Trials, watermark removal and compression align; several named benefits do not |
| **Total** | **84** | **100** | External Console/device tasks excluded |

### External Certification Status: **PENDING**

External tasks are reported separately and do not lower the 84/100 codebase score.

## 1. Google Play Billing Certification Audit

### Dependency and Policy Status

- Flutter package: `in_app_purchase` 3.3.0.
- Resolved Android dependency: Google Play Billing Library 8.0.0.
- Merged manifest contains `com.android.vending.BILLING`.
- Merged manifest contains `com.google.android.play.billingclient.version = 8.0.0`.
- Billing Library 8 remains accepted for new releases and updates until 31 August 2027 according to the [Google Play Billing deprecation schedule](https://developer.android.com/google/play/billing/deprecation-faq).
- No Billing Library upgrade was performed during release certification because the current version is supported and the locked build is stable.

### Purchase Flow — Application Audit Pass

- Product ID is centralized as `patram_premium_monthly`.
- Product title, description and localized price originate from Google Play product details.
- Purchase uses the Play billing client through the Flutter plugin.
- Premium is not granted for a pending transaction.
- Premium is granted only for a purchased or restored event matching the configured product, Google Play verification source, and a non-empty verification payload.
- Successful purchases that require completion are acknowledged through Play Billing.
- Purchase-start failure produces a recoverable failed state.

### Restore Purchases — Application Audit Pass

- Restore is available explicitly to users.
- Restore is also requested during billing initialization.
- A valid restored purchase re-establishes the encrypted local entitlement.
- Automated coverage verifies a simulated reinstall/restore flow.
- Real reinstall behavior still requires Play license testing.

### Premium Unlock — Application Audit Pass

- Entitlement state is encrypted at rest.
- Trial history survives Premium grant/revocation.
- OCR and Smart Card usage decisions are idempotent by operation identifier.
- PDF watermark and compression behavior read the same entitlement repository.

### Cancelled Purchase Handling — Application Audit Pass

- A cancelled purchase does not grant Premium.
- The purchase surface returns to a usable non-busy state.
- No document state is modified by cancellation.

### Failed Purchase Recovery — Application Audit Pass

- Purchase-start, purchase-stream and entitlement-processing errors are represented as recoverable states.
- Retry reinitializes billing and restore remains available.
- Unacknowledged owned purchases can be surfaced again by Play restoration.
- Play-specific error and process-death cases remain part of physical billing certification.

### Subscription State — Certification Fail

The local model records only a cached Premium flag, verification timestamp and purchase token. It does not authoritatively model or reconcile:

- renewal;
- cancellation with access retained until expiry;
- expiry;
- grace period;
- account hold;
- pause;
- refund;
- revocation;
- chargeback; or
- linked/replaced subscription tokens.

### Purchase Verification — Certification Fail

`VerifyPlayPurchase` validates client evidence only. A value named `serverVerificationData` is a token intended to be sent to a trusted verifier; its presence does not prove that Google has validated the purchase.

Google's current billing integration guidance defines server verification before entitlement grant, and its security guidance recommends `Purchases.subscriptionsv2.get`, lifecycle synchronization, and Real-time Developer Notifications:

- [Integrate Google Play Billing](https://developer.android.com/google/play/billing/integrate)
- [Billing backend integration](https://developer.android.com/google/play/billing/backend)
- [Fight fraud and abuse](https://developer.android.com/google/play/billing/security)
- [Subscription lifecycle](https://developer.android.com/google/play/billing/lifecycle/subscriptions)

This cannot be repaired safely by trusting more client state. Certification requires a trusted verification service and an approved change to Patram's current no-network architecture, or removal of subscription sales from this release.

## 2. Premium Contract Alignment

### Free Contract

| Rule | Audit result | Evidence |
|---|---|---|
| Unlimited document scanning | PASS | No total scan-count paywall |
| Maximum 25 pages per document | PASS | `ScanBatch.absoluteMaximumPages = 25` |
| Watermark always enabled | PASS | Every Free PDF request receives the bilingual watermark |
| Two OCR sessions | PASS | Separate encrypted counter with idempotent operation IDs |
| Maximum 25 pages per OCR session | PASS | OCR consumes the 25-page-limited approved session |
| Two Smart Card generations | PASS | Separate encrypted counter with idempotent session IDs |

### Premium Contract

| Rule | Audit result | Certification note |
|---|---|---|
| Unlimited pages | FAIL | Scanner and session architecture enforce an absolute 25-page ceiling for every user |
| Unlimited OCR | PASS | Premium bypasses the two-session counter within the current document ceiling |
| Unlimited Smart Card | PASS | Premium bypasses the two-generation counter |
| Watermark removal | PASS | Premium exports receive no Patram watermark |
| Watermark customization | FAIL | No customization capability exists |
| PDF Compression | PASS | Premium can select Low, Medium or High |
| Insert Pages | FAIL — contract mismatch | Session page insertion exists through scanning, but it is not a Premium post-save capability |
| Delete Pages | FAIL — contract mismatch | Session page deletion exists, but it is not Premium-gated or post-save Library editing |
| Replace Pages | FAIL — contract mismatch | Session page replacement exists, but it is not Premium-gated or post-save Library editing |
| Merge PDFs | FAIL | No PDF merge capability exists |
| Encrypted Backup & Restore | FAIL — contract mismatch | Implemented as a safety capability available to all users, not a Premium entitlement |

### Required Contract Decision

Before the subscription is activated, the product owner must choose one truthful release contract:

1. sell only the benefits that the current application actually provides; or
2. formally unfreeze product scope and implement, budget, test, and certify the missing/gated benefits in a future development sprint.

No unsupported benefit is currently advertised on the in-app Premium page. Play listing text and subscription descriptions must follow the approved, implemented subset.

## 3. Production Audit

| Area | Result | Evidence |
|---|---|---|
| Android Manifest | PASS | Release merge inspected |
| Minimum Android | PASS | API 29 / Android 10 |
| Target Android | PASS | API 36 / Android 16; meets the announced 31 August 2026 Play requirement |
| Camera permission | PASS | Declared |
| Camera hardware | PASS | Optional, preventing unnecessary device exclusion |
| Biometric permission | PASS | Declared |
| Broad storage permission | PASS | Absent |
| Audio permission | PASS | Removed |
| Internet permission | PASS | Absent from merged release manifest |
| Cleartext traffic | PASS | Disabled |
| Android automatic backup | PASS | Disabled; explicit encrypted backup is user-controlled |
| Google Play Billing permission | PASS | Present |
| Billing version metadata | PASS | Present, version 8.0.0 |
| R8/resource shrinking | PASS | Enabled and release build succeeds |
| Upload-signing configuration | PASS | Supports `key.properties` or environment variables and rejects partial configuration |
| Upload key available | EXTERNAL PENDING | No owner upload key or `key.properties` is present |
| Launcher branding | PASS | Patram legacy, adaptive, round and monochrome assets present |
| Splash branding | PASS | Pre-Android-12 and Android 12+ day/night resources present |
| Application name | PASS | `Patram (पत्रम्)` |
| Privacy screen | PASS | In-app policy and external public-policy link present |
| Support/About screen | PASS | Version, privacy, support, licenses and open-source notices present |
| Public policy endpoint | EXTERNAL PENDING | `https://patram.app/privacy` must be published and verified |
| Support operations | EXTERNAL PENDING | `support@patram.app` must be active and monitored |

Google Play requires new apps and updates to target Android 16 / API 36 from 31 August 2026; this candidate already targets API 36. See the [Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL).

## 4. Physical Device Test Plan

The final pass/fail matrix is:

`docs/release/SPRINT_13_PHYSICAL_DEVICE_TEST_MATRIX.md`

It contains:

- Android 10, Android 13 and Android 16 device records;
- Camera, OCR, PDF, Smart Card, battery, startup, rotation, share, print and process-recovery checks;
- Google Play purchase, pending, cancellation, restore, reinstall, renewal, expiry, grace, hold, refund and revocation scenarios;
- performance, storage, large-text, TalkBack and dark-mode gates;
- exact PASS/FAIL/BLOCKED/NOT RUN status rules;
- evidence requirements and role-based sign-off.

No physical-device or Play license-test result was available in this workspace. Every such row remains clearly marked NOT RUN or BLOCKED; the report makes no certification claim from emulator or automated tests alone.

## 5. Release Validation

| Command | Result |
|---|---|
| `flutter analyze` | PASS — zero issues |
| `flutter test` | PASS — 102 tests |
| `flutter build appbundle --release` | PASS |
| R8 and resource shrinking | PASS |
| CameraX dependency resolution | PASS |

The build emits one non-blocking maintenance warning: `cryptography_flutter` still applies the Kotlin Gradle Plugin in a form that a future Flutter version may reject. It does not affect the current Flutter 3.44.0 release build and was not changed during certification.

## Release Artifact

| Property | Value |
|---|---|
| File | `build/app/outputs/bundle/release/app-release.aab` |
| Size | 124,862,012 bytes |
| Size | 119.08 MiB |
| SHA-256 | `EFE5E78C8581D97E7E72801F4BCD85E2FAD18693922CF670A9F5E04D7A8D15A1` |
| Signature | Unsigned |
| Classification | Release validation artifact, not Play upload artifact |

Retain with the signed release:

- `build/app/outputs/mapping/release/mapping.txt`
- `build/app/outputs/native-debug-symbols/release/native-debug-symbols.zip`

## Remaining Release Blockers

### Application/Engineering

1. Add trusted Google Play purchase verification and subscription lifecycle reconciliation, or remove subscriptions from v1.0.
2. Resolve the final Premium contract mismatch before selling the subscription.

These are existing certification blockers identified directly by the requested billing and contract audit. No new feature request has been added by this report.

### Google Play Console

1. Complete developer identity and payments-profile verification.
2. Create and activate `patram_premium_monthly`, its base plan, pricing, regions and any offer.
3. Configure Play App Signing and upload-certificate records.
4. Upload a signed candidate to an internal-testing track.
5. Add billing license testers and execute the billing lifecycle matrix.
6. Complete the Data Safety form using the final data flows.
7. Publish and attach the public privacy-policy URL.
8. Complete target audience (13+), content rating, ads declaration, app access, category and store-listing declarations.
9. Upload mapping and native-symbol files.
10. Review the Play pre-launch report, SDK notices, policy status and device catalog.
11. Confirm subscription disclosures, cancellation access and customer-support information.

### Manual/Operational

1. Configure the owner-controlled upload key and rebuild the final signed AAB.
2. Verify the final signature and record new artifact/certificate hashes.
3. Execute every Android 10/13/16 physical-device matrix row and attach evidence.
4. Activate and monitor `support@patram.app`.
5. Publish and verify `https://patram.app/privacy`.
6. Record product-owner approval for the implemented Patram branding.
7. Obtain QA, billing, security, product and release-owner sign-off.

## Files Created or Modified in Sprint 13

Created:

- `docs/release/SPRINT_13_PHYSICAL_DEVICE_TEST_MATRIX.md`
- `docs/release/SPRINT_13_CERTIFICATION_REPORT.md`

Application, Android platform, build configuration and automated test source files were not modified.

## Final Certification Statement

The Patram Flutter/Android candidate is build-stable and ready for controlled Play internal testing. It is not yet eligible for an honest “Engineering Complete” or production approval statement because authoritative subscription verification and the explicit Premium contract remain unresolved in the product implementation.

After those two engineering/contract blockers are closed, the remaining gates are Google Play Console configuration, signing, public operational endpoints, and physical-device validation.
