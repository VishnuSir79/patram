# Sprint 10 Production Readiness Report

Audit date: 25 July 2026  
Candidate version: `1.0.0+1`  
Application ID: `in.patram.app`  
Decision: **Not approved for public production**

## Executive assessment

The Flutter and Android build foundations are healthy: static analysis is
clean, automated tests cover the principal implemented workflows, the release
bundle builds with R8 and resource shrinking, native libraries meet 16 KB page
alignment, and the release manifest has no Internet or broad media permission.

Patram is not ready for public launch against its frozen PRD. Several P0
product, privacy, localization, durability, signing, and physical-device gates
remain open. Sprint 10 did not add those missing user-facing capabilities.

## QA audit

| Area | Evidence | Result |
|---|---|---|
| Library | Empty/loading/search/sort/rename/duplicate/favorite/delete controller and widget coverage | Implemented subset passes; full multi-page viewer and Trash are missing |
| Scanner | Camera controls, lifecycle, crop, detection, cleanup, 25-page boundary unit coverage | Logic passes; physical camera and permission-denial matrix not run |
| Session Review | Selection, reorder, undo/redo, lazy image loading, large-text coverage | Pass |
| OCR | Ordered queue, retry, cancellation, typed ML Kit mapping | Pass in automated tests; locked corpus and physical-device accuracy not run |
| OCR Editor | Split view, edit, find/replace, undo/redo, autosave and save coverage | Pass |
| PDF | Ordered searchable generation, retry, cancellation, sharing/printing state coverage | Pass in tests; 25-page physical performance not run |
| Smart ID | All supported policies, side rules, layout, 300-DPI composition and controller coverage | Pass in tests; complete physical scan-to-export flow not run |
| Settings | Theme, language, authentication, storage and cache tests | Pass for implemented subset; backup, erase-all and support controls are missing |
| Navigation | Initial route, Settings → Privacy back stack, Smart ID → Library back stack | Pass |
| Localization | Library, OCR Editor, Settings, Privacy have English/Hindi copy | Blocked: Scanner, Session Review, Enhancement, OCR, PDF and Smart ID remain English-only |

## Accessibility and adaptive UI

- Material 3 is enabled globally.
- Shared controls use padded Material tap targets and explicit 48 dp minimums.
- Safe areas and bounded content widths are used.
- Automated checks cover 200% text, phone rotation, tablet-sized constraints,
  dark mode, session review, enhancement controls, Library, and Settings.
- Scanner overlays and several processing screens have explicit semantics.

Open gates:

- TalkBack completion of scan → OCR → edit → save → search → export → delete
  has not been run on a physical Android device.
- Large-font and rotation coverage is incomplete for every Scanner, OCR, PDF,
  and Smart ID state.
- Core workflow screens are not localized to Hindi.
- No Android phone, tablet, or emulator was available during this audit.

## Performance summary

### Confirmed safeguards

- Session thumbnails are 256 px and cached in a 40-entry LRU.
- Session previews are bounded to 1600 px and cached in a 3-entry LRU.
- Live document detection analyzes a maximum 720 px image.
- Enhancement previews are bounded to 1600 px.
- OCR now downsamples unusually large sources to a maximum 4096 px decode
  boundary before recognition.
- OCR processes pages sequentially.
- Smart ID composition and PDF generation run in worker isolates.
- PDF source pages are decoded sequentially and bounded by the selected
  compression preset.
- Long-running exports and OCR provide progress and cancellation.
- Cold launch no longer waits for recursive cache/library size measurement.
- App-wide theme rebuilds now select only actual appearance/language/lock
  settings.
- Audited text, focus, scroll, lifecycle, stream, isolate and camera
  controllers have disposal or cancellation paths.

### Release size

| Artifact or split estimate | Compressed size |
|---|---:|
| Complete AAB | 116.66 MiB |
| arm64-v8a delivery estimate before Play recompression | 26.61 MiB |
| armeabi-v7a delivery estimate before Play recompression | 23.91 MiB |
| x86_64 delivery estimate before Play recompression | 41.09 MiB |

The arm reference estimates remain under Patram's 40 MiB initial-download
budget. Only Play Console or `bundletool get-size total` with a device spec can
produce the authoritative delivered size.

### Measurements still required

No Android device was connected, so none of these PRD gates can be certified:

- cold launch p75 ≤ 2.0 s and p95 ≤ 3.0 s;
- one-page and 25-page Latin/Devanagari/mixed OCR timing;
- 25-page searchable PDF p90 ≤ 45 s;
- peak memory ≤ 300 MB;
- cancellation p95 ≤ 1 s;
- battery, thermal, low-memory and low-storage behavior.

Run the frozen benchmark corpora on BD-1, BD-2 and BD-3 using a signed release
build before production approval.

## Android release audit

| Check | Result |
|---|---|
| Min SDK | API 29 / Android 10 |
| Target and compile SDK | API 36 / Android 16 |
| Android 14–16 static compatibility | No orientation/resizability restriction; edge-to-edge-capable Flutter surface; predictive-back callback enabled |
| Permissions | Camera and device authentication only; no Internet, audio, storage or broad media access |
| Backups | Cloud and device-transfer extraction explicitly exclude all app data |
| Recents/screenshots | Protected with Android `FLAG_SECURE` |
| Cleartext traffic | Disabled |
| Android auto backup | Disabled |
| R8 | Minification and resource shrinking enabled; release build and mapping output required for every candidate |
| 16 KB page size | All arm64-v8a and x86_64 release native libraries passed ELF alignment inspection |
| CameraX dependency | Explicit AndroidX Concurrent dependency resolves release compilation |
| Signing | Configuration prepared; no upload key provisioned |

Final unsigned candidate:

- Artifact: `build/app/outputs/bundle/release/app-release.aab`
- Size: 122,328,327 bytes (116.66 MiB)
- SHA-256:
  `DF46A5BC76DD6FBD150A6EC7D5440DD28507E1026ADAF2142985B2AF750597A1`
- Packaging: completed with R8 and resource shrinking
- Signing state: unsigned; not uploadable until the release owner provisions
  the upload key

Google Play requires 16 KB page-size support for applicable Android 15+
submissions:
[Android 16 KB guidance](https://developer.android.com/guide/practices/page-sizes).
Android 16 enforces edge-to-edge and enables predictive-back animations for
API 36 targets:
[Android 16 behavior changes](https://developer.android.com/about/versions/16/behavior-changes-16).

## Risk report

### P0 — launch blockers

1. **Document content is not encrypted at rest.** Library images and OCR text
   are stored as ordinary app-private files and JSON. This contradicts the
   frozen privacy and security requirements.
2. **Required MVP surfaces are missing.** Welcome/Privacy onboarding,
   encrypted backup/restore, Trash/restore, complete document viewer,
   erase-all, support access, and backup status are absent.
3. **Durable workflow recovery is incomplete.** Active scan, OCR, PDF metadata,
   and Smart ID repositories are memory-backed and do not survive process
   death.
4. **Localization is incomplete.** Most capture-to-export screens are
   English-only.
5. **No physical-device release qualification exists.** Camera, OCR accuracy,
   Android 14–16 behavior, accessibility, memory, startup, battery, thermal,
   system share/print and benchmark budgets remain unverified.
6. **No public compliant privacy-policy URL or support contact exists.**
7. **The AAB is unsigned.** Upload-key configuration is ready, but the release
   owner must provision and protect the key.
8. **The launcher icon is still Flutter's default artwork.**

### P1 — high risks

1. Gallery import is shipped despite being excluded from the frozen MVP screen
   inventory.
2. Library opening shows only a cover-page summary instead of navigable pages
   and relevant search matches.
3. Immediate permanent deletion does not provide the frozen 30-day Trash
   safety model.
4. Search scans the in-memory OCR corpus synchronously; the fixed
   100-document/500-page p95 budget is unmeasured.
5. x86_64 estimated delivery size exceeds Patram's internal 40 MiB target,
   although supported ARM estimates pass.
6. No independently reviewed dependency inventory, threat model, SBOM, or
   vulnerability scan is recorded for this release.

## Play Store readiness score

| Category | Score |
|---|---:|
| Build quality and automated verification | 14 / 15 |
| Android technical compliance | 14 / 15 |
| Implemented workflow QA | 10 / 15 |
| Performance evidence | 1 / 10 |
| Accessibility and localization | 4 / 10 |
| Privacy, security and durability | 3 / 20 |
| Play operations, policy and signing | 6 / 15 |
| **Total** | **52 / 100** |

**Play Store Readiness Score: 52/100 — NOT READY**

Public submission should remain blocked until every P0 item is closed and the
signed candidate passes the frozen physical-device and corpus gates.
