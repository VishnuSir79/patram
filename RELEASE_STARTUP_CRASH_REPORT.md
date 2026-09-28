# Patram Release Startup Crash Report

## Status

**Resolved.**

The release-only startup crash was reproduced, de-obfuscated, traced to an
R8-removed reflective constructor, fixed in the release shrinker rules, and
validated with the rebuilt release APK.

## Reported Failure

- Device report: Samsung S20 FE 5G
- Behavior: the release APK installed successfully and crashed immediately
  after launch
- Control result: the debug APK launched successfully
- Failure class: release-only Android startup failure

## Exact Root Cause

ML Kit discovers its component registrars from Android manifest metadata and
instantiates them through reflection.

The effective release R8 configuration preserved classes implementing
`com.google.firebase.components.ComponentRegistrar`, but it did not preserve
their public no-argument constructors. R8 therefore retained the manifest
class names while removing the constructors required by reflective component
discovery.

The release log recorded these failures before the crash:

- `CommonComponentRegistrar.<init>` — `NoSuchMethodException`
- `TextRegistrar.<init>` — `NoSuchMethodException`
- `VisionCommonRegistrar.<init>` — `NoSuchMethodException`
- `ComponentDiscovery` — `Invalid component registrar`

Because the text registrar could not be instantiated, ML Kit's text-recognition
component was absent. `TextRecognition.getClient(...)` then encountered a null
internal component while `OcrProcessor` was created during
`MainActivity.configureFlutterEngine()`.

The R8 mapping file de-obfuscated the fatal stack to:

1. `com.google.mlkit.vision.text.TextRecognition.getClient(TextRecognition.java:1)`
2. `in.patram.app.OcrProcessor.<init>(OcrProcessor.kt:18)`
3. `in.patram.app.MainActivity.configureFlutterEngine(MainActivity.kt:40)`

This explains why the debug APK worked: the debug build does not perform the
same release shrinking and constructor removal.

## Release Startup Audit

| Area | Result |
|---|---|
| ProGuard/R8 shrinking | Root cause confirmed |
| Minification/obfuscation | Release-only trigger confirmed |
| Missing keep rules | Public registrar constructors were not retained |
| Flutter plugin registration | Present and not the failing path |
| Android manifest | ML Kit provider, discovery service, and registrar metadata present |
| Application class | No faulty custom Application initialization identified |
| Initialization before `runApp()` | Dart initialization was not the cause |
| Native crash | None; failure was a Java `NullPointerException` |
| Release-only code path | R8 optimization was the only causal difference |

## Fix

Modified:

- `android/app/proguard-rules.pro`

Added a narrowly scoped member-retention rule:

```proguard
-keepclassmembers class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
```

The rule preserves only the no-argument constructors required by Firebase/ML
Kit component discovery. Minification, obfuscation, and resource shrinking
remain enabled.

No Flutter source, OCR behavior, billing, premium logic, security logic, UI, or
business logic was modified.

## Validation

### R8 Verification

- The original release `usage.txt` listed the public constructors of all three
  ML Kit registrars as removed.
- The rebuilt release no longer lists those constructors as removed.
- The registrar class names remain aligned with the manifest metadata.

### Static and Automated Validation

- `flutter analyze`: **PASS — no issues found**
- `flutter test`: **PASS — 116 tests passed**
- `flutter build apk --release`: **PASS**

### Runtime Validation

The original release failure was reproduced on an Android API 36 emulator
before the fix. The rebuilt release APK then installed successfully on an
Android API 37 emulator.

Three independent force-stop and cold-launch cycles passed:

| Attempt | Launch result | Process after launch |
|---|---|---|
| 1 | `Status: ok` | Alive, PID 3823 |
| 2 | `Status: ok` | Alive, PID 4207 |
| 3 | `Status: ok` | Alive, PID 4512 |

After the third launch:

- `MainActivity` was the top resumed activity.
- No Patram fatal exception was present.
- No invalid ML Kit registrar warning was present.
- No ML Kit registrar `NoSuchMethodException` was present.

The Samsung S20 FE 5G was not connected to this workstation during validation.
The identical release failure was reproduced on API 36 and the fix was
validated on API 37; a final reinstall on the Samsung device remains the
recommended OEM confirmation.

## Release APK

- Output:
  `build/app/outputs/flutter-apk/app-release.apk`
- Size: `212,397,436` bytes (`202.6 MiB`)
- SHA-256:
  `91D77F9AA077EEE62851CDB9FCBF7855B3E050F29E67104D76ABDBD8EB406310`
- Zip alignment: **PASS**
- APK Signature Scheme v2: **PASS**
- Signer used for this local test artifact: Android debug certificate

The artifact is a release-mode APK suitable for local device confirmation. A
Play Store submission must continue to use the configured production upload
key rather than the local test certificate.

## Resolution Confirmation

The release startup crash caused by R8 removing the ML Kit component registrar
constructors is resolved in the rebuilt release APK.
