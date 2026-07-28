# Sprint 13 Physical Device Certification Matrix

**Product:** Patram (पत्रम्)  
**Candidate version:** `1.0.0+1`  
**Application ID:** `in.patram.app`  
**Required operating systems:** Android 10 / API 29, Android 13 / API 33, Android 16 / API 36

## Status Rules

Use only these results:

- **PASS** — the exact release-signed candidate passed and evidence is attached.
- **FAIL** — a reproducible defect or unmet budget was observed and linked.
- **BLOCKED** — the test could not run because a named prerequisite was unavailable.
- **NOT RUN** — no result has been collected.
- **N/A** — the check does not apply to that operating-system tier.

Emulator evidence may supplement the record, but it cannot certify camera behavior, Google Play Billing, memory, battery, thermal behavior, share targets, print services, biometric authentication, or process death.

## Candidate and Device Record

| Tier | Device model | RAM | Android build fingerprint | Play Store version | Candidate SHA-256 | Tester/date | Status |
|---|---|---:|---|---|---|---|---|
| Android 10 / API 29 | Not recorded | — | Not recorded | Not recorded | Not recorded | Not run | NOT RUN |
| Android 13 / API 33 | Not recorded | — | Not recorded | Not recorded | Not recorded | Not run | NOT RUN |
| Android 16 / API 36 | Not recorded | — | Not recorded | Not recorded | Not recorded | Not run | NOT RUN |

## Core Certification Matrix

| ID | Area | Procedure | Pass condition | API 29 | API 33 | API 36 | Evidence/defect |
|---|---|---|---|---|---|---|---|
| C-01 | Clean install | Install from a Play internal-testing track and launch | Correct Patram name, icon and splash; no Flutter branding; no crash | NOT RUN | NOT RUN | NOT RUN | — |
| C-02 | Startup | Measure five cold and five warm launches | Cold-launch p75 ≤ 2.0 s and p95 ≤ 3.0 s; no blank or frozen frame | NOT RUN | NOT RUN | NOT RUN | — |
| C-03 | Camera permission | Test allow, deny, deny permanently and recovery through Settings | Clear recovery path; only Camera permission requested for scanning | NOT RUN | NOT RUN | NOT RUN | — |
| C-04 | Camera lifecycle | Exercise rear/front camera, flash, autofocus, tap focus, pinch zoom, background/resume and rotation | Preview and controls recover without crash, stale controller or blocked camera | NOT RUN | NOT RUN | NOT RUN | — |
| C-05 | Capture and crop | Capture bright, dim, skewed and partially occluded documents; auto crop, manual crop, rotate and retake | Original remains recoverable; approved crop is correct; controls remain responsive | NOT RUN | NOT RUN | NOT RUN | — |
| C-06 | Multi-page scan | Capture and reorder a 25-page document; attempt page 26 as Free | Pages remain ordered and reversible; page 26 is rejected with approved Free-limit copy | NOT RUN | NOT RUN | NOT RUN | — |
| C-07 | OCR English | Run the locked English OCR set, cancel once and retry once | Page order preserved; editable text produced; accuracy and timing budgets recorded | NOT RUN | NOT RUN | NOT RUN | — |
| C-08 | OCR Hindi | Run the locked Devanagari OCR set, cancel once and retry once | Devanagari text is editable; no page loss; accuracy and timing budgets recorded | NOT RUN | NOT RUN | NOT RUN | — |
| C-09 | OCR mixed script | Run the locked English/Hindi mixed-script set | Both scripts are retained in the correct page order and remain editable | NOT RUN | NOT RUN | NOT RUN | — |
| C-10 | OCR Free trial | Run three distinct OCR sessions of up to 25 pages | Sessions 1–2 proceed; session 3 shows the approved trial-ended message | NOT RUN | NOT RUN | NOT RUN | — |
| C-11 | OCR Premium | Purchase Premium through a license account, then run further OCR sessions | Valid Premium state permits additional OCR sessions and survives process restart | NOT RUN | NOT RUN | NOT RUN | — |
| C-12 | OCR Editor | Edit, find, replace, undo, redo, change page, rotate and restart the process | Text autosaves separately from images; edits and selection recover correctly | NOT RUN | NOT RUN | NOT RUN | — |
| C-13 | Image PDF | Export A4 and Letter PDFs using all available margin settings | Every page is present, ordered, legible and correctly sized | NOT RUN | NOT RUN | NOT RUN | — |
| C-14 | Searchable PDF | Export a 25-page searchable PDF from reviewed OCR | Text selection/search works; visual page remains the source of truth; p90 ≤ 45 s | NOT RUN | NOT RUN | NOT RUN | — |
| C-15 | Free PDF contract | Export a Free PDF | Medium compression is enforced and bilingual Patram watermark appears on every page | NOT RUN | NOT RUN | NOT RUN | — |
| C-16 | Premium PDF contract | Export a Premium PDF at Low, Medium and High compression | Compression choice is applied and Patram watermark is absent | NOT RUN | NOT RUN | NOT RUN | — |
| C-17 | Smart Card | Generate supported single- and double-sided portrait/landscape IDs; recrop and retake | Correct A4 alignment, aspect ratio and page output; originals preserved | NOT RUN | NOT RUN | NOT RUN | — |
| C-18 | Smart Card trial | Complete two Free generations and attempt a third | First two proceed; third shows the approved trial-ended message | NOT RUN | NOT RUN | NOT RUN | — |
| C-19 | Smart Card Premium | Restore or purchase Premium and generate again | Valid Premium state permits additional generations | NOT RUN | NOT RUN | NOT RUN | — |
| C-20 | Share | Share a generated PDF to two compatible apps; cancel the chooser once | Android Sharesheet opens; successful handoff and cancellation return safely | NOT RUN | NOT RUN | NOT RUN | — |
| C-21 | Print | Open print preview, change printer/page range and cancel once | All pages preview in order; cancellation and return are safe | NOT RUN | NOT RUN | NOT RUN | — |
| C-22 | Rotation | Rotate during scan, crop, session review, OCR, editor, PDF, Smart Card, Settings and backup | No lost selection, progress, text, session state or clipped primary action | NOT RUN | NOT RUN | NOT RUN | — |
| C-23 | Process recovery | Force-stop during scan, OCR, PDF export, Smart Card composition and backup/restore | Supported operations recover safely; no duplicate charge/use count, partial commit or plaintext residue | NOT RUN | NOT RUN | NOT RUN | — |
| C-24 | Memory | Complete capture, enhancement, OCR and export for the 25-page benchmark | Peak proportional-set memory ≤ 300 MB; no low-memory crash; decoding remains bounded | NOT RUN | NOT RUN | NOT RUN | — |
| C-25 | Battery and thermal | Run two consecutive 25-page workflows under Android profiling | No runaway background work; cancellation stops processing; measurements and thermal state recorded | NOT RUN | NOT RUN | NOT RUN | — |
| C-26 | Storage pressure | Run scan, OCR, PDF and backup with low storage | Clear failure, no corrupt Library, no partial committed output and safe retry | NOT RUN | NOT RUN | NOT RUN | — |
| C-27 | Erase and privacy | Clear cache, Trash/restore/delete, Erase All Data and relaunch | Cache clear preserves Library; erase removes local data, keys and recovery state | NOT RUN | NOT RUN | NOT RUN | — |
| C-28 | Large text and TalkBack | Complete primary workflows at 200% font scale with TalkBack | Logical focus order, actionable labels, announced progress/errors, no clipped blocking action | NOT RUN | NOT RUN | NOT RUN | — |
| C-29 | Dark mode | Exercise every primary screen in Light, Dark and System modes | Material 3 contrast, scanner guidance, dialogs and document previews remain usable | NOT RUN | NOT RUN | NOT RUN | — |
| C-30 | Android 13 themed icon | Enable themed icons and inspect launcher variants | Monochrome Patram mark is recognizable and contains no Flutter branding | N/A | NOT RUN | NOT RUN | — |
| C-31 | Android 16 behavior | Exercise edge-to-edge layout, predictive back, camera and process recovery | Insets and back stack are correct; no API 36 compatibility regression | N/A | N/A | NOT RUN | — |

## Google Play Billing Certification Matrix

These checks require an active `patram_premium_monthly` subscription, an uploaded release signed for a Play test track, and Play license-test accounts. Purchase tokens and order IDs must be redacted in shared evidence.

| ID | Billing scenario | Procedure | Required result | API 29 | API 33 | API 36 | Evidence/defect |
|---|---|---|---|---|---|---|---|
| B-01 | Product discovery | Open Premium on a Play-installed clean account | Play-sourced localized product title, price and billing period are available | NOT RUN | NOT RUN | NOT RUN | — |
| B-02 | Successful purchase | Buy `patram_premium_monthly` with a license tester | Purchase is verified, acknowledged within policy limits and unlocks Premium once | NOT RUN | NOT RUN | NOT RUN | — |
| B-03 | User cancellation | Cancel from the Play purchase sheet | No entitlement is granted; app returns to a usable Free state | NOT RUN | NOT RUN | NOT RUN | — |
| B-04 | Payment error | Exercise declined/error response | No entitlement is granted; retry remains possible and no duplicate transaction starts | NOT RUN | NOT RUN | NOT RUN | — |
| B-05 | Pending purchase | Use a delayed payment instrument and complete it later | Pending does not unlock; completed purchase unlocks exactly once | NOT RUN | NOT RUN | NOT RUN | — |
| B-06 | App-process death | Kill Patram after payment and before in-app completion | Relaunch recovers and processes the owned purchase without double grant | NOT RUN | NOT RUN | NOT RUN | — |
| B-07 | Restore | Clear local entitlement state, then choose Restore Purchase | Active subscription is restored without a second charge | NOT RUN | NOT RUN | NOT RUN | — |
| B-08 | Reinstall | Uninstall, reinstall from Play and restore | Active subscription is recovered for the purchasing Play account | NOT RUN | NOT RUN | NOT RUN | — |
| B-09 | Renewal | Allow a test subscription to renew | Entitlement remains active and renewal is not processed as a new trial/purchase | NOT RUN | NOT RUN | NOT RUN | — |
| B-10 | Cancellation before expiry | Cancel auto-renewal in Play | Premium remains until Play expiry time and then ends | NOT RUN | NOT RUN | NOT RUN | — |
| B-11 | Grace period | Force a test payment failure with grace enabled | Access follows the approved entitlement policy and Play state | NOT RUN | NOT RUN | NOT RUN | — |
| B-12 | Account hold/paused | Move the test subscription to hold or pause | Premium access is removed while the subscription is inactive | NOT RUN | NOT RUN | NOT RUN | — |
| B-13 | Expiry | Allow the test subscription to expire | Premium is revoked and Free data access remains intact | NOT RUN | NOT RUN | NOT RUN | — |
| B-14 | Refund/revocation | Refund and revoke the test order | Premium is revoked promptly; no local document is deleted | NOT RUN | NOT RUN | NOT RUN | — |
| B-15 | Account switch | Change the active Play account and relaunch | Entitlement follows verified purchase ownership without cross-account leakage | NOT RUN | NOT RUN | NOT RUN | — |
| B-16 | Offline launch | Launch with an already verified entitlement while offline, then reconnect | Offline policy is deterministic; reconnect reconciles authoritative status | NOT RUN | NOT RUN | NOT RUN | — |

## Premium Contract Certification

Record evidence against the final approved commercial contract. A benefit must not be advertised or sold until the matching row passes.

| Benefit | Required tier | Implementation audit | Device result | Evidence/defect |
|---|---|---|---|---|
| Unlimited document scanning with maximum 25 pages per Free document | Free | Implemented | NOT RUN | — |
| Free bilingual PDF watermark | Free | Implemented | NOT RUN | — |
| Two OCR sessions, maximum 25 pages each | Free | Implemented | NOT RUN | — |
| Two Smart Card generations | Free | Implemented | NOT RUN | — |
| Unlimited OCR sessions | Premium | Implemented | NOT RUN | — |
| Unlimited Smart Card generations | Premium | Implemented | NOT RUN | — |
| Patram watermark removal | Premium | Implemented | NOT RUN | — |
| PDF compression presets | Premium | Implemented | NOT RUN | — |
| Unlimited pages per document | Premium | **NOT IMPLEMENTED — current validated ceiling is 25 pages** | BLOCKED | Product/architecture decision required |
| Watermark customization | Premium | **NOT IMPLEMENTED** | BLOCKED | Feature must not be listed for sale |
| Insert pages after save | Premium | **NOT IMPLEMENTED AS A PAID POST-SAVE CAPABILITY** | BLOCKED | Existing session editing is not equivalent |
| Delete pages after save | Premium | **NOT IMPLEMENTED AS A PAID POST-SAVE CAPABILITY** | BLOCKED | Existing session editing is not equivalent |
| Replace pages after save | Premium | **NOT IMPLEMENTED AS A PAID POST-SAVE CAPABILITY** | BLOCKED | Existing session editing is not equivalent |
| Merge PDFs | Premium | **NOT IMPLEMENTED** | BLOCKED | Feature must not be listed for sale |
| Encrypted backup and restore | Premium | Implemented as a safety capability available to all users | BLOCKED | Commercial contract decision required |

## Evidence Package

Attach all of the following:

- Signed candidate AAB SHA-256 and signing-certificate fingerprints.
- Play App Signing and upload-certificate fingerprints.
- Play internal-testing release identifier and installation evidence.
- Device model, RAM, build fingerprint, Play Store version, tester and date for each tier.
- Android Studio startup, memory, CPU, battery and thermal profiler exports.
- Locked OCR corpus version/hash and per-script accuracy/timing results.
- 25-page PDF timing log and representative output.
- Redacted Play test order IDs and lifecycle-state evidence.
- Process-kill, low-storage, cancellation and encrypted-backup tamper logs.
- TalkBack, 200% text, rotation, dark-mode, launcher and splash screenshots/video.
- Play Console pre-launch report, automated device-test report and policy status.
- R8 mapping and native debug-symbol archives retained with the release.

## Sign-off

| Role | Name | Date | Decision | Signature/evidence |
|---|---|---|---|---|
| QA Lead | — | — | PENDING | — |
| Android Release Engineer | — | — | PENDING | — |
| Billing Owner | — | — | PENDING | — |
| Security Engineer | — | — | PENDING | — |
| Product Owner | — | — | PENDING | — |
| Production Release Manager | — | — | PENDING | — |

At creation, every physical-device and Play billing certification result is **NOT RUN**, **BLOCKED**, or **N/A**. This document does not claim device, billing, or production certification.
