# Branding Integration Report

**Product:** Patram (पत्रम्)

**Report date:** 29 July 2026

**Release:** `1.0.0+1`

## Final Status

**PRODUCTION BRANDING APPROVED**

Patram's approved plum, ivory, and copper document mark is integrated
successfully across the Android launcher, adaptive icon, splash experience,
Android 13 themed icon, and in-app About presentation. Application behavior,
commercial rules, data processing, and security boundaries are unchanged.

## Branding Source

The approved master remains:

`assets/brand/patram_app_icon.png`

| Property | Value |
|---|---|
| Dimensions | 512 × 512 pixels |
| SHA-256 | `EC53C9C736A9E69BC5F4071299D536A6ECFD5A3F1067C63224237C4B0B7E241B` |
| Flutter asset registration | Verified in `pubspec.yaml` |
| Release AAB inclusion | Verified |

Previously verified launcher raster assets were not regenerated.

## Branding Verification

### Launcher Icon

**PASS**

- The launcher uses `@mipmap/ic_launcher`.
- The round launcher uses `@mipmap/ic_launcher_round`.
- Square and round files visually match the approved master.
- No default Flutter launcher artwork remains in the shipping resources.

| Density | Standard icon | Round icon |
|---|---:|---:|
| mdpi | 48 × 48 | 48 × 48 |
| hdpi | 72 × 72 | 72 × 72 |
| xhdpi | 96 × 96 | 96 × 96 |
| xxhdpi | 144 × 144 | 144 × 144 |
| xxxhdpi | 192 × 192 | 192 × 192 |

### Adaptive Icon

**PASS**

- Android 8+ adaptive icon resources are present under `mipmap-anydpi-v26`.
- The plum brand color is the adaptive background.
- The approved ivory document and copper fold/glyph form the foreground.
- Standard and round adaptive icon declarations use the same approved layers.

### Splash Screen

**PASS**

- Pre-Android 12 day/night launch themes use the Patram splash background.
- Android 12+ day/night launch themes use the Patram animated-icon boundary.
- The splash mark now uses the approved plum rounded field, ivory document,
  copper fold, and copper Patram glyph.
- Android's resource compiler accepted every splash resource in the release
  build.

### About Screen

**PASS**

- The approved Flutter asset is displayed on the Support & About screen.
- The product name is shown as `Patram (पत्रम्)`.
- The logo has localized accessibility semantics in English and Hindi.
- The existing version, privacy, and support behavior is unchanged.
- The updated widget test verifies the asset path, brand name, and semantic
  label.

### App Name

**PASS**

- Flutter application title: `Patram (पत्रम्)`.
- Android application label: `Patram (पत्रम्)`.
- The About screen uses the same bilingual product name.

### Android Manifest

**PASS**

The source and merged release manifests resolve:

```text
android:icon="@mipmap/ic_launcher"
android:roundIcon="@mipmap/ic_launcher_round"
android:label="Patram (पत्रम्)"
```

The release manifest remains API 29 minimum and API 36 target. No permission,
component, intent, backup, or security configuration was changed for branding.

### Android 13 Monochrome Icon

**PASS**

- Android 13 adaptive icon declarations include a monochrome layer.
- The monochrome vector preserves both the document outline and identifiable
  Patram glyph for themed launchers.
- Standard and round Android 13 declarations reference the same monochrome
  source.

### Notification Icon

**NOT APPLICABLE**

Patram does not currently include a notification framework, notification
channel, push-messaging integration, or notification permission. No unused
notification icon was introduced.

## Release Validation

Validation was completed using Flutter 3.44.0 stable and Dart 3.12.0.

| Check | Result |
|---|---|
| Branding-specific About widget test | PASS — 7 settings/About tests |
| `flutter analyze` | PASS — zero issues |
| `flutter test --reporter compact` | PASS — all 115 tests |
| `flutter build appbundle --release` | PASS |
| Android resource compilation | PASS |
| Adaptive and monochrome resources packaged | PASS |
| Splash resources packaged | PASS |
| Approved Flutter brand asset packaged | PASS |
| R8 missing rules | None |

The build produced the existing non-blocking future-toolchain notice for
`cryptography_flutter` and Kotlin's built-in migration. It did not affect
analysis, tests, resource compilation, or the release build.

## Release Artifact

| Property | Value |
|---|---|
| File | `build/app/outputs/bundle/release/app-release.aab` |
| Size | 132,373,128 bytes |
| Size | 126.24 MiB |
| Build time | 28 July 2026, 16:09:37 IST |
| SHA-256 | `6ED4BA8B779D155EAA92B8BCE0BF3AF33E71FE3AE6146082AB2DB65B7AD42C70` |
| Signature | Unsigned validation artifact |

Bundle inspection found 19 relevant branding entries, including:

- the approved in-app PNG;
- adaptive foreground and Android 13 monochrome vectors;
- pre-Android 12 and Android 12+ splash resources; and
- standard and round launcher icons for all five required densities.

## Scope Integrity

Files changed for this branding integration:

- `android/app/src/main/res/drawable/ic_launcher_monochrome.xml`;
- `android/app/src/main/res/drawable/patram_splash_mark.xml`;
- `lib/features/settings/presentation/pages/support_about_page.dart`;
- `test/features/settings/settings_controller_and_page_test.dart`; and
- `BRANDING_INTEGRATION_REPORT.md`.

The Dart change is limited to displaying the approved asset, bilingual product
name, and accessibility label on the existing About screen. It contains no
state, navigation, storage, networking, entitlement, or domain behavior.

The following areas remain unchanged:

- Billing and Google Play purchase verification;
- OCR recognition, editing, trial limits, and recovery;
- Premium entitlement and feature gating;
- encryption, secure storage, backup integrity, and app lock;
- scanner, document, PDF, Smart Card, library, and settings business rules;
- dependencies, Flutter configuration, Android Gradle configuration, and
  Android permissions.

## Repository Verification

The branding changes and this report are committed together. The final working
tree is clean, with no generated build output staged or tracked.

## Production Branding Decision

Branding integrated successfully.

Launcher, adaptive, splash, About, app-name, manifest, density, and Android 13
monochrome checks pass. The final production branding is approved.
