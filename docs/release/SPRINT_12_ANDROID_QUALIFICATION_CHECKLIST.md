# Sprint 12 Android Production Qualification Checklist

Candidate: Patram `1.0.0+1`  
Application ID: `in.patram.app`  
Required device tiers: Android 10 / API 29, Android 13 / API 33, Android 16 / API 36

This checklist is a release gate. A row is not passed until a release-signed
candidate is exercised on physical hardware and the evidence link, device
model, build fingerprint, tester, date, and result are recorded. Emulator-only
evidence may supplement but cannot replace camera, memory, battery, share, or
print evidence.

## Device record

| Tier | Device and RAM | Build fingerprint | Patram AAB/version | Tester/date | Status |
|---|---|---|---|---|---|
| Android 10 / API 29 | Not recorded | Not recorded | `1.0.0+1` | Not run | OPEN |
| Android 13 / API 33 | Not recorded | Not recorded | `1.0.0+1` | Not run | OPEN |
| Android 16 / API 36 | Not recorded | Not recorded | `1.0.0+1` | Not run | OPEN |

## Required matrix

Run every row on all three device tiers unless the row explicitly names a
single tier.

| Area | Qualification procedure | Pass condition | API 29 | API 33 | API 36 |
|---|---|---|---|---|---|
| Install and startup | Clean install, first launch, warm launch, five cold launches | Correct Patram icon/splash/name; no crash; cold-launch p75 ≤ 2.0 s and p95 ≤ 3.0 s | NOT RUN | NOT RUN | NOT RUN |
| Welcome and privacy | Complete English and Hindi onboarding, open backup choice, accept | 13+ scope, Local Only default, data-loss warning, OCR warning and optional encrypted backup are understandable and accessible | NOT RUN | NOT RUN | NOT RUN |
| Camera permission | Allow, deny, deny permanently, return from Settings | No dead end; no audio, storage, media, network-state, or Internet permission requested | NOT RUN | NOT RUN | NOT RUN |
| Camera capture | Rear/front camera, flash, focus, zoom, rotate/background/resume | Preview, capture and lifecycle recover without stale camera ownership or crash | NOT RUN | NOT RUN | NOT RUN |
| Crop and multi-page scan | Auto crop, manual corners, rotate, retake, 25-page document | Originals remain recoverable; order is stable; free limit copy appears at page 25 | NOT RUN | NOT RUN | NOT RUN |
| OCR | Latin, Devanagari and mixed locked corpus; cancel and retry | Page order preserved; editable review shown; confidence behavior is honest; benchmark budgets pass | NOT RUN | NOT RUN | NOT RUN |
| OCR trial | Run three distinct OCR sessions on a clean free install | First two proceed; third shows the exact trial-ended copy; existing documents remain accessible | NOT RUN | NOT RUN | NOT RUN |
| OCR Editor | Edit, find/replace, undo/redo, page and line navigation, process restart | Reviewed text autosaves separately from images and survives restart | NOT RUN | NOT RUN | NOT RUN |
| PDF | Image/searchable, A4/Letter, margins, free watermark, Premium removal | Correct order; bilingual free watermark on every page; print-ready output; 25-page searchable PDF p90 ≤ 45 s | NOT RUN | NOT RUN | NOT RUN |
| Share | Share PDF to at least two compatible targets, then cancel once | Android Sharesheet works; Patram reports only local handoff; no retained plaintext cache | NOT RUN | NOT RUN | NOT RUN |
| Print | Print preview to Android print service and cancel once | All pages render in order at correct paper size; cancellation returns safely | NOT RUN | NOT RUN | NOT RUN |
| Smart ID | Single/double sided samples, portrait/landscape, recrop/retake, two trials plus third attempt | Correct A4 composition and aspect ratio; first two free generations work; third is blocked with exact copy | NOT RUN | NOT RUN | NOT RUN |
| Encrypted backup | Create, cancel, tamper, wrong passphrase, restore, low storage, process kill | No plaintext archive; tampering/wrong passphrase fail closed; current Library changes only after authenticated transactional restore | NOT RUN | NOT RUN | NOT RUN |
| Billing | Play license tester purchase, pending, cancel, restore, renewal, expiry, refund/revoke, reinstall | Price/period are Play-sourced; acknowledged purchase restores after reinstall; revoked entitlement is removed | NOT RUN | NOT RUN | NOT RUN |
| Process recovery | Kill during scan, OCR, PDF, Smart ID, backup create and backup restore | Stable workflows recover automatically; backup is crash-safe and requests passphrase again; no partial commit | NOT RUN | NOT RUN | NOT RUN |
| Rotation and adaptive layout | Rotate every workflow state; phone/tablet window; 200% font | No lost selection/progress, clipped action, unreadable text, or destructive accidental action | NOT RUN | NOT RUN | NOT RUN |
| TalkBack and keyboard | Complete primary workflow and Settings with TalkBack; keyboard on tablet | Logical focus order, announced progress/errors, 48 dp targets and actionable labels | NOT RUN | NOT RUN | NOT RUN |
| Memory | Capture, enhance, OCR and export 25 representative pages | Peak proportional-set memory ≤ 300 MB; no low-memory crash; decoded images remain bounded | NOT RUN | NOT RUN | NOT RUN |
| Battery and thermal | Repeated 25-page workflow under Android power profiler | No runaway background work; no processing after cancellation; acceptable thermal behavior recorded | NOT RUN | NOT RUN | NOT RUN |
| Storage and erase | Fill storage near failure, clear cache, Trash/restore/delete, Erase All Data | Clear failure; saved data survives cache clear; erase removes encrypted data, keys and recovery journals | NOT RUN | NOT RUN | NOT RUN |
| Dark mode and screenshots | Light/dark/system, scanner, dialogs, recents | Material 3 contrast remains usable; document content is obscured in recents/screenshots | NOT RUN | NOT RUN | NOT RUN |
| Android 13 themed icon | Enable themed icons | Patram monochrome mark is recognizable and has no Flutter branding | N/A | NOT RUN | NOT RUN |
| Android 16 behavior | Edge-to-edge, predictive back, camera and process recovery | Insets and back behavior are correct; no API 36 compatibility regression | N/A | N/A | NOT RUN |

## Evidence package

Attach the following before signing off:

- Android Studio profiler exports for startup, memory, CPU, energy and thermal
  runs;
- locked OCR corpus version and per-script accuracy/timing result;
- 25-page PDF timing log and output;
- screenshots/video for onboarding, themed icon, dark mode, large text,
  TalkBack focus and all limit messages;
- Play license-test order IDs and lifecycle results with tokens redacted;
- process-kill, low-storage, cancellation and tamper-test logs;
- final signed AAB SHA-256, Play App Signing certificate fingerprints, mapping
  file, native-debug-symbol archive and Play Console pre-launch report.

## Sign-off

Release QA, Android engineering, security, product and the release owner must
all sign this checklist. At creation time every physical-device gate is
**OPEN / NOT RUN**; this document does not claim device qualification.
