# Release APK Installation Report

**Product:** Patram (पत्रम्)  
**Date:** 29 July 2026  
**Affected artifact:** Android release APK  
**Packaging resolution:** COMPLETE  
**Physical Samsung installation:** PENDING DEVICE CONNECTION

## Incident

The debug APK installed successfully on a Samsung S20 FE 5G, while the release
APK failed with:

```text
App not installed as package appears to be invalid.
```

The release build task itself completed successfully.

## Root Cause

The original release APK was unsigned.

`android/app/build.gradle.kts` configured release signing only when either
`android/key.properties` or all four `PATRAM_UPLOAD_*` environment values were
available. Neither source was configured. Gradle therefore completed
`assembleRelease` without attaching a signing configuration and emitted an
APK that Android Package Manager correctly rejected.

The original artifact produced:

```text
DOES NOT VERIFY
ERROR: Missing META-INF/MANIFEST.MF
```

The APK was otherwise zip-aligned, structurally readable, and packaged with
the expected manifest and ABIs. The installation failure was signing-only and
was not caused by Flutter code or application logic.

## Packaging Fix

`android/app/build.gradle.kts` now fails release tasks immediately unless all
release-signing values are configured.

This prevents `flutter build apk --release` and other explicitly requested
release tasks from silently publishing another unsigned, invalid artifact.
Debug builds remain unaffected.

For this local-device release APK, the existing Android debug keystore was
provided through the four `PATRAM_UPLOAD_*` environment variables for the
build process only:

- no signing password was written to the repository;
- no `key.properties` file was created;
- no new keystore was generated; and
- the signer matches the certificate used by the existing debug APK.

This local signer is not the Google Play upload key. The production AAB must
be built with the authorized Patram upload keystore.

## Signing Verification

The rebuilt release APK passes `apksigner verify`.

| Check | Result |
|---|---|
| APK verifies | PASS |
| Signers | 1 |
| Signer | `C=US, O=Android, CN=Android Debug` |
| Certificate SHA-256 | `DDDF70EAE389ECAA3EAA4A96384DC9F3EAF9DF768BDC5272D79614FA72140BD2` |
| Debug/release local signer match | PASS |

### Signature Schemes

| Scheme | Result | Release relevance |
|---|---|---|
| v1 / JAR | Not used | Not required for Patram's API 29 minimum |
| v2 | VERIFIED | Required installation signature; supported from Android 7 |
| v3 | Not used | Optional; key-rotation scheme, not required for installation |
| v3.1 | Not used | Optional; not required for installation |
| v4 | Not used | Optional incremental-ADB sidecar, not an APK installation requirement |
| SourceStamp | Not used | Optional |

APK Signature Scheme v2 is sufficient for every supported Patram device
because Patram's minimum SDK is 29.

## Zip Alignment

`zipalign -c -P 16 4` completed successfully.

- standard APK entries are aligned;
- uncompressed native libraries meet 16 KiB page-alignment verification; and
- the artifact is compatible with current Android native-library packaging
  requirements.

## Package Integrity

| Check | Result |
|---|---|
| `apksigner verify` | PASS |
| `zipalign` verification | PASS |
| `aapt` manifest parsing | PASS |
| Package name | `in.patram.app` |
| Version | `1.0.0` |
| Version code | `1` |
| Minimum SDK | 29 |
| Target SDK | 36 |
| Application name | `Patram (पत्रम्)` |
| Launch activity | `in.patram.app.MainActivity` |

The packaged manifest is readable and contains the expected application ID,
version, SDK range, label, and launcher activity.

## ABI Packaging

| ABI | Packaged | Device relevance |
|---|---|---|
| `arm64-v8a` | Yes | Samsung S20 FE 5G |
| `armeabi-v7a` | Yes | Supported 32-bit Android devices |
| `x86_64` | Yes | Emulator/testing support |

The Samsung S20 FE 5G's required `arm64-v8a` libraries are present.

## Release Artifact

| Property | Value |
|---|---|
| Path | `build/app/outputs/flutter-apk/app-release.apk` |
| Size | 212,397,436 bytes |
| SHA-256 | `D8F6E869630ACE49A53729AE3BA4DB91D8A91285CED32BE39C88C9962FBDB909` |
| Build type | Release |
| Alignment | Verified |
| Signature | Verified v2 |

## Installation Qualification

No physical Android device was visible to ADB during final validation:

```text
List of devices attached
```

The APK now satisfies Android's package-integrity prerequisites and uses the
same certificate as the existing debug APK. The previous unsigned-package
failure is resolved at the artifact level.

Physical installation on the Samsung S20 FE 5G could not be executed from this
environment. It remains the final external confirmation step and must not be
reported as passed until the handset is connected or the rebuilt APK is
installed manually.

Recommended ADB verification after connecting the handset with USB debugging:

```text
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell pm path in.patram.app
adb shell am start -n in.patram.app/.MainActivity
```

## Files Changed

- `android/app/build.gradle.kts`
  - prevents unsigned release packaging;
- `RELEASE_APK_INSTALLATION_REPORT.md`
  - records the diagnosis and verification.

No Flutter source, business logic, UI, OCR, Premium, Billing, branding, asset,
manifest, dependency, or application behavior was modified for this fix.

## Release Decision

**PACKAGING AND SIGNING FIX VERIFIED**

The newly built release APK is signed, aligned, manifest-valid, ABI-complete,
and no longer has the defect that caused Android to identify the package as
invalid.

**PHYSICAL INSTALLATION CONFIRMATION PENDING**

The local APK is signed with the Android debug certificate for device testing
only. Google Play release artifacts must use the authorized Patram upload key.
