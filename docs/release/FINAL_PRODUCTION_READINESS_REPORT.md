# Patram v1.0 Final Production Readiness Report

**Assessment date:** 27 July 2026  
**Candidate:** Sprint 12 engineering build  
**Current readiness score:** **70 / 100**  
**Target readiness:** 95–100 / 100  
**Production decision:** **BLOCKED — NOT APPROVED**

## Decision

Patram's local application engineering is in strong release-candidate condition: static analysis is clean, 102 automated tests pass, the release bundle builds with shrinking enabled, at-rest protection and encrypted backup are implemented, and the main Free/Premium controls are wired.

Patram is not yet ready for public Play Store submission. The remaining work is not cosmetic. Purchase verification, Play Console billing lifecycle tests, signing, public legal/support endpoints, physical-device qualification, and alignment of advertised Premium benefits are required release gates.

The current `app-release.aab` is an **unsigned validation artifact**, not an official production artifact.

## Readiness Score

| Area | Score | Maximum | Assessment |
|---|---:|---:|---|
| Build quality and automation | 15 | 15 | Analyzer clean, tests pass, release bundle builds |
| Android technical compliance | 14 | 15 | API 29–36 configuration and manifest are sound; signed release absent |
| Core workflow implementation | 13 | 15 | Major flows implemented; physical end-to-end evidence pending |
| Performance qualification | 1 | 10 | Budgets exist, but representative-device measurements are not recorded |
| Accessibility and localization | 7 | 10 | Architecture and automated coverage exist; physical TalkBack/large-text evidence pending |
| Privacy, security, and durability | 15 | 20 | Strong local security/backup; independent audit and live policy endpoint pending |
| Play operations and monetization | 5 | 15 | Billing client integrated; backend verification and Play lifecycle testing absent |
| **Total** | **70** | **100** | **Below production threshold** |

## Verified Release Evidence

| Gate | Result |
|---|---|
| Flutter SDK | 3.44.0 stable |
| Dart SDK | 3.12.0 |
| `flutter analyze` | Pass — zero issues |
| `flutter test` | Pass — 102 tests |
| `flutter build appbundle --release` | Pass |
| R8/resource shrinking | Pass |
| Android minimum | API 29 / Android 10 |
| Android target | API 36 / Android 16 |
| `INTERNET` permission | Absent |
| Camera hardware requirement | Optional |
| Google Play Billing permission | Present |
| Billing Client | 8.0.0 |
| Application name | `Patram (पत्रम्)` |

## Artifact

| Property | Value |
|---|---|
| Path | `build/app/outputs/bundle/release/app-release.aab` |
| Size | 124,862,012 bytes / 119.08 MiB |
| SHA-256 | `EFE5E78C8581D97E7E72801F4BCD85E2FAD18693922CF670A9F5E04D7A8D15A1` |
| Signing | Unsigned |
| Classification | Validation artifact |

The R8 mapping file and native debug-symbol archive must be retained with the final signed release.

## Security and Privacy Assessment

### Ready

- Local document images, OCR text, Smart ID data, metadata, and recovery state use encrypted storage.
- Local encryption keys are protected through Android Keystore.
- Backup archives use AES-256-GCM authenticated encryption.
- Portable backup keys use Argon2id passphrase derivation.
- Backup versions and cryptographic parameters are validated before processing.
- Backup restore is transactional and rejects tampering and wrong passphrases.
- Interrupted backup operations are detected and incomplete output is cleaned.
- No backup passphrase is persisted.
- The app retains no Android `INTERNET` permission.
- User data deletion and Erase All Data flows exist.

### Open

- A trusted purchase-verification service is not implemented.
- No independent application threat model or cryptographic design review has been signed off.
- Dependency vulnerability and software-bill-of-materials evidence are not recorded.
- The public privacy-policy URL and support mailbox are not live-verified.

## Billing and Premium Assessment

### Implemented

- Product query, purchase, restore, state observation, and purchase completion.
- Encrypted local entitlement cache.
- Two-session Free OCR trial.
- Two-generation Free Smart Card trial.
- Bilingual Free PDF watermark.
- Premium watermark removal.
- Premium PDF compression controls.
- Entitlement checks integrated through module public interfaces.

### Blocking Gaps

- Client-side purchase evidence is not a security boundary. The app lacks Google Play Developer API verification and Real-time Developer Notification handling.
- Expiry, refund, revocation, chargeback, grace period, account hold, and renewal cannot be authoritatively enforced.
- `patram_premium_monthly` is not confirmed active in Play Console and has not passed licensed purchase testing.
- Trial counters are local and can be reset by uninstalling or erasing all app data.
- Requested benefits do not match the frozen product baseline:
  - Unlimited Pages conflicts with the 25-page validated ceiling.
  - Custom watermark is not implemented.
  - Merge PDFs is not implemented.
  - Insert, Delete, and Replace are existing core document controls and were not converted into paid-only actions.
  - Encrypted backup remains available to all users because it is a data-safety capability.

No unsupported Premium benefit should appear in the app or Play listing. Product, legal, pricing, and architecture owners must approve one truthful entitlement contract before submission.

## Android Qualification Assessment

The release configuration targets Android 16 and supports Android 10 onward, but configuration is not a substitute for physical testing.

The following must be executed on Android 10, Android 13, and Android 16 before approval:

- Cold/warm startup and process recreation.
- Camera permission grant, denial, and permanent denial.
- Front/back camera, focus, zoom, flash, capture, crop, rotation, and 25-page sessions.
- OCR in English, Hindi, mixed scripts, poor lighting, skew, and high page counts.
- OCR Editor autosave, undo/redo, find/replace, rotation, and large text.
- PDF image/searchable generation, watermarking, compression, cancellation, retry, share, and print.
- Smart ID front/back workflows, retake/recrop, trial limits, and export.
- Backup creation, restore, wrong password, corruption, cancellation, and process interruption.
- Billing purchase, pending, cancel, restore, reinstall, renewal, expiry, refund, and revocation.
- Memory pressure, battery consumption, storage growth, cache cleanup, and Erase All Data.
- TalkBack, keyboard navigation, 200% font scale, rotation, tablets, dark mode, and Hindi layouts.

The execution sheet is `docs/release/SPRINT_12_ANDROID_QUALIFICATION_CHECKLIST.md`. All physical-device gates are currently open.

## P0 Blockers

| Blocker | Required closure evidence |
|---|---|
| Server-authoritative Google Play purchase verification and lifecycle handling | Production verification endpoint, Play Developer API integration, RTDN handling, security review, and passing lifecycle tests |
| Play Console product configuration and billing license testing | Active product/base plan, test-account evidence for all purchase and subscription states |
| Truthful Premium entitlement contract | Approved product decision and exact alignment between implementation, UI, Play listing, pricing, and frozen documents |
| Upload-key signing | Owner-controlled key configuration, signed AAB, signature verification, new SHA-256 record |
| Android 10/13/16 physical qualification | Completed checklist with device/build identifiers, measurements, defects, retest evidence, and QA sign-off |
| Live privacy/support operations and Play declarations | Reachable public policy, monitored support mailbox, completed Data Safety/target audience/subscription declarations |

## P1 Risks

- Device-local trial counters can be reset after uninstall or Erase All Data.
- `cryptography_flutter` emits a future Kotlin/Flutter build-compatibility warning.
- Play-delivered device download size has not been measured; the universal AAB is 119.08 MiB.
- Priority support is not operational and must not be marketed until it has an owner and service process.
- The first repository-owned Patram mark lacks recorded brand-owner approval.
- Security threat modeling, an SBOM, dependency vulnerability review, and an independent backup-format review remain outstanding.
- Representative-device startup, memory, image-processing, PDF, battery, and accessibility measurements remain unrecorded.

## Required Path to Approval

1. Approve a Premium entitlement contract that matches the actual product and frozen limits.
2. Implement trusted purchase verification and subscription lifecycle synchronization, or remove paid subscriptions from v1.0.
3. Configure `patram_premium_monthly` in Play Console and complete licensed billing tests.
4. Publish the privacy policy, activate support operations, and complete Play Console declarations.
5. Execute and sign off the Android 10/13/16 qualification checklist.
6. Configure the owner-controlled upload key and rebuild.
7. Re-run analysis, tests, and the signed release build.
8. Verify the signature, record the final bundle SHA-256 and size, retain mapping/symbols, and conduct final release-board review.

## Final Production Decision

**PATRAM v1.0 IS NOT PRODUCTION APPROVED.**

The current engineering build is suitable for controlled internal qualification. It must not be presented as Play Store Ready, Production Approved, or the official v1.0 Release Candidate while any P0 blocker remains.

Approval may be reconsidered only after all P0 closure evidence is attached and the final signed bundle passes the complete validation and physical-device qualification gates.

