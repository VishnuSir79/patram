# Patram Final Production Audit Report

**Product:** Patram (पत्रम्)  
**Version:** 1.0.0+1  
**Audit date:** 30 July 2026  
**Engineering status:** Release-candidate validation passed  
**Public production status:** Blocked by owner-controlled release configuration

## Executive decision

The current codebase is a valid engineering release candidate. Flutter analysis,
the complete automated test suite, Android release lint, R8/resource shrinking,
release AAB compilation, release APK compilation, signature verification, and
16 KB native-library alignment checks all pass.

No existing feature or architectural boundary was removed. The scanner and
enhancement work from Prompt 01 and the UI/UX work from Prompt 02 remain intact.

The generated artifacts are qualification artifacts signed with the machine's
existing Android debug key. They are not production-upload artifacts. Public
release remains blocked until the release owner supplies the Patram upload key,
production purchase-verification configuration, a verified public privacy
policy and support endpoint, Play Console configuration, and physical-device /
Play internal-track results.

## Phase 1 — Code audit

### Completed

- Upgraded validation to Flutter 3.44.8 stable and Dart 3.12.2.
- Confirmed zero Dart analyzer findings.
- Confirmed no `TODO`, `FIXME`, ad-hoc `print`, or `debugPrint` calls in
  application or Android production sources.
- Removed unused direct dependencies:
  - `cupertino_icons`
  - `cryptography_flutter`
- Removed duplicate obsolete Android splash resources while retaining the
  required base resource.
- Consolidated adaptive icon resources for the Android 10 minimum SDK.
- Corrected Android Storage Access Framework grant handling so missing or
  partial URI flags cannot cause a backup picker crash.
- Updated release documentation to match Trash, Erase All Data, encrypted local
  storage, required signing, and actual ML Kit diagnostics behavior.

### Deliberate retention decisions

- OpenCV 4.13.0 remains pinned. Android lint reports OpenCV 5.0.0.1, but a major
  computer-vision dependency migration without scanner regression testing would
  be inappropriate in a final release-polish sprint.
- Flutter's current stable Android template still uses the compatibility flags
  `android.newDsl=false` and `android.builtInKotlin=false` with AGP 9.0.1.
  Upstream tooling emits deprecation advisories, but removing those flags before
  Flutter and every Android plugin complete the built-in Kotlin migration would
  add release risk.

## Phase 2 — Performance audit

### Implemented optimizations

- Camera preview analysis uses a dedicated single-thread executor, preventing
  live edge detection from queuing behind capture, crop, enhancement, storage,
  or PDF work.
- Google ML Kit recognizers are created lazily on first OCR use.
- PDFBox resources are initialized lazily on first PDF merge instead of during
  app startup.
- OpenCV initialization remains lazy and process-wide.
- R8 and resource shrinking are enabled for release.
- Material icon tree shaking reduced the packaged Material icon font by 98.9%.
- Existing visible-image decoding, thumbnail caching, active-page processing,
  isolate work, responsive bounds, and Riverpod `select` usage were preserved.

### Size findings

The AAB contains arm64-v8a, armeabi-v7a, and x86_64 variants. OpenCV and ML Kit
are the dominant payloads. Removing x86_64 would reduce upload size but would
also remove supported device/emulator compatibility, so it was not done.
Google Play delivers ABI-specific splits rather than the full multi-ABI bundle
to a device.

Runtime startup, memory, battery, GPU frame timing, OCR latency, and large-PDF
latency require a profile/release build on representative physical devices.
No device was connected to this environment, so no synthetic timing is
reported as a physical-device result.

## Phase 3 — Release optimization

| Check | Result |
|---|---|
| Flutter release compilation | PASS |
| Android App Bundle | PASS |
| Release APK | PASS |
| R8 minification | PASS |
| Resource shrinking | PASS |
| R8 mapping output | PASS |
| PDFBox optional JPEG-2000 suppression | PASS; limited to the unused optional adapter |
| ML Kit reflective registrar keep rule | PASS |
| Native ABI packaging | PASS: arm64-v8a, armeabi-v7a, x86_64 |
| 16 KB APK zip alignment | PASS |
| 16 KB ELF LOAD alignment | PASS for every arm64-v8a and x86_64 library |

The local APK verifies with APK Signature Scheme v2. V1, v3, v3.1, v3.2, and v4
are not present in this qualification APK. V2 supports every Patram device
because the minimum SDK is Android 10 / API 29. Google Play App Signing will
sign the APK splits generated from the production AAB.

Flutter's generated `libapp.so` does not contain conventional GNU RELRO. This is
an expected Flutter security-scanner false positive: Dart AOT code does not use
the conventional PLT/GOT relocation mechanism. Every packaged C/C++ runtime,
Flutter engine, OpenCV, ML Kit, and JNI library reports GNU RELRO.

## Phase 4 — Security audit

### Passed

- `android:allowBackup="false"`.
- Cloud backup and device transfer exclude every Patram-owned storage domain.
- Cleartext traffic is disabled.
- Release manifest contains no debug or test-only flag.
- FileProvider is not exported and exposes only Patram image-export and
  PDF-merge cache directories.
- All library-provided activities, providers, receivers, and services are
  non-exported except the launcher activity and AndroidX's
  permission-protected profile installer receiver.
- Broad media and legacy external-storage permissions are removed.
- Camera is optional at install time and requested only at scan time.
- Temporary decrypted files are cleared on secure lifecycle transitions.
- Stored document images, OCR text, Smart ID content, and metadata use
  authenticated encryption with Android Keystore-backed key protection.
- Purchase verification fails closed when the HTTPS verifier or Ed25519 public
  key is absent.
- No keystore, API key, signing secret, or production credential is tracked.

### Final release permissions

- `android.permission.CAMERA`
- `android.permission.USE_BIOMETRIC`
- `android.permission.USE_FINGERPRINT` from the authentication library
- `android.permission.INTERNET`
- `com.android.vending.BILLING`
- an app-scoped dynamic-receiver protection permission generated by AndroidX

Internet access is required for Google Play Billing, Patram's secure entitlement
verification, and limited ML Kit diagnostics. The privacy onboarding, in-app
policy, and Data Safety draft now state this accurately. Google states that ML
Kit text input and recognized output stay on-device, while limited device, app,
performance, usage, size, event, and error metrics may be transmitted for
diagnostics.

## Phase 5 — Play Store readiness

### Engineering checks

| Item | Result |
|---|---|
| Application ID | `in.patram.app` |
| Version | `1.0.0+1` |
| Minimum SDK | 29 / Android 10 |
| Target SDK | 36 / Android 16 |
| Compile SDK | 36 |
| Android 13 compatibility | PASS by API/configuration audit |
| Android 14 compatibility | PASS by API/configuration audit |
| Android 15 compatibility | PASS by API/configuration and 16 KB audit |
| Android 16 compatibility | PASS by target/API audit; physical test pending |
| Adaptive icon | PASS |
| Android 13 monochrome icon | PASS |
| Privacy screen | PASS |
| Data Safety technical draft | Updated |
| Billing client integration | PASS; production verifier configuration pending |

Google Play requires API 36 for new apps and updates from 31 August 2026. Patram
already targets API 36. Google Play also requires 16 KB page-size support for
apps targeting Android 15 and later; the final APK passes both package and ELF
alignment checks.

### Terms decision

The Premium screen links to Google Play's subscription terms and subscription
management. Patram does not contain a separate developer-authored Terms of Use
because no legally approved terms were supplied. Legal ownership must decide
whether a separate public terms document is required for the launch regions;
engineering should not invent binding legal terms.

## Phase 6 — Branding

- Application name is localized as `Patram` and `पत्रम्`.
- Tagline is `Every Document Has A Story.`
- The final mark uses a green gradient, white document, scanner corners, and an
  integrated leaf, with no text inside the icon.
- Standard launcher icons exist at mdpi, hdpi, xhdpi, xxhdpi, and xxxhdpi.
- Round icon PNGs have verified transparent corners.
- Adaptive foreground/background assets are packaged.
- Android 13 monochrome assets are packaged.
- Branded Android 12+ and legacy splash resources are packaged.
- Welcome and Support & About surfaces use the same approved mark, name, and
  tagline.
- Play Store icon:
  - path: `assets/brand/patram_play_store_icon.png`
  - format: 512 × 512, 32-bit RGBA PNG
  - size: 234,954 bytes

## Phase 7 — Feature and bug audit

Automated coverage passes for scanner state/recovery, crop adjustment, image
enhancement, document sessions, OCR, OCR editor, PDF and Smart ID composition,
Library operations, Premium contracts and gating, encrypted storage, backup,
Settings, onboarding, routing/back stack, dark mode, rotation, and 200% text
scaling.

The audit additionally confirmed:

- OCR and PDFBox no longer add avoidable startup initialization.
- capture-frame work and heavy processing cannot starve each other's executor;
- original images remain non-destructive inputs;
- provider rebuild tests cover the resolved Library repository initialization
  crash;
- scan preparation and recovery tests remain passing;
- backup URI permission retention now handles every valid flag combination and
  safely falls back to a one-time grant.

Physical camera quality, auto-capture behavior, print destinations, share
targets, biometric prompts, billing purchase states, process death, OEM memory
pressure, and battery performance cannot be certified without real devices and
Play license-test accounts.

## Phase 8 — Final validation

| Command or check | Result |
|---|---|
| `flutter analyze` | PASS — 0 issues |
| `flutter test` | PASS — 123 tests |
| Android `lintRelease` | PASS — 0 errors |
| `flutter build appbundle --release` | PASS |
| `flutter build apk --release` | PASS |
| AAB JAR signature verification | PASS |
| APK signature verification | PASS — v2 |
| APK 16 KB zip alignment | PASS |
| Native 16 KB ELF alignment | PASS |

Android lint retains four advisory warnings:

- one major-version availability notice for OpenCV 5; and
- three Bouncy Castle trust-manager findings inside a transitive PDF dependency.

R8's `usage.txt` confirms the flagged Bouncy Castle EST/TLS classes are removed
from the release, so those three findings are not reachable application code.

## Artifacts

### Play Store bundle

- Path: `build/app/outputs/bundle/release/app-release.aab`
- Size: 132,891,339 bytes (126.7 MiB)
- SHA-256:
  `827EDC205E8AAA5018D1E822B4232E6CD1E6F575E8EAB98D932791D8ACAA94C9`
- Signing: qualification-only Android debug certificate

### Local qualification APK

- Path: `build/app/outputs/flutter-apk/app-release.apk`
- Size: 212,873,578 bytes (203.0 MiB)
- SHA-256:
  `6D75BC1D6F0EFD4355143F72126F1BF6FC49A868EC1301613D878304CD3A3E50`
- Signing: qualification-only Android debug certificate, APK Signature
  Scheme v2

## Blocking actions before public production

### P0 — Owner-controlled

1. Create and securely back up the Patram upload key, then rebuild the AAB with
   production upload signing. Never upload the qualification artifact above.
2. Deploy and configure the production purchase-verification service, then pass
   `PATRAM_PURCHASE_VERIFICATION_URL` and
   `PATRAM_ENTITLEMENT_PUBLIC_KEY` to the production build.
3. Configure and activate the exact Premium subscription product in Play
   Console, complete license testing, and validate purchase, pending, renewal,
   expiry, grace, account-hold, refund, revocation, cancellation, offline, and
   restore behavior through Google Play.
4. Publish a mobile-app privacy policy at a verified public URL and update
   `PatramContact` if its final address differs. The current
   `https://patram.app/privacy` path could not be verified, and the domain
   currently presents a separate Patram file-sharing product.
5. Verify ownership and operation of `support@patram.app`.
6. Complete the Data Safety form using the updated ML Kit and billing
   disclosures.
7. Run the release through Play internal testing and the physical-device matrix
   on Android 10, 13, 15/16 KB, and 16, including camera, OCR, PDF, Smart ID,
   billing, print/share, rotation, process recovery, startup, memory, battery,
   and long-session thermal behavior.

### P1 — Release-owner decision

- Obtain legal approval for launch regions, teen audience, privacy wording, and
  whether separate Patram Terms of Use are required.
- Capture final store screenshots, descriptions, category/tags, content rating,
  and support metadata from the production-signed internal-test build.
- Review Play Console's generated per-device download size and compatibility
  report.

## Readiness score

- Engineering release-candidate readiness: **97 / 100**
- Public Play production readiness: **88 / 100**

The score difference is entirely due to production credentials, public policy
publication, Play Console state, and physical-device/Play qualification that
cannot be completed from the source workspace.

## Final recommendation

**Approve this codebase for production-signed Google Play internal testing.**

**Do not promote to public production until every P0 owner-controlled action is
closed and the final production-signed AAB is rebuilt and re-hashed.**

