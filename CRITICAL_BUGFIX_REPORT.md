# Critical Bugfix Report

**Product:** Patram (पत्रम्)  
**Date:** 29 July 2026  
**Affected area:** Library Riverpod lifecycle  
**Reported device:** Samsung S20 FE 5G  
**Resolution status:** RESOLVED

## Incident

The application could crash after scanning a document and then reopening or
rebuilding the Library provider.

```text
LateInitializationError:
Field '_repository' has already been initialized.
```

The stack trace terminated in `LibraryController.build()` in
`library_provider.dart`.

## Root Cause

`LibraryController` is a Riverpod `Notifier`. Its `build()` method watched the
library repository, clock, and ID-factory providers and assigned their values
to three `late final` fields:

- `_repository`;
- `_clock`; and
- `_createId`.

Riverpod may rerun `Notifier.build()` on the same notifier instance when a
watched dependency is invalidated or changes. Reopening the secure application
state and refreshing the Library can invalidate that dependency graph.

The first build initialized the fields successfully. A later build attempted
to assign them again on the same controller instance, which is illegal for
`late final` and caused the reported runtime exception.

This was a lifecycle error, not duplicate repository creation inside the data
layer.

## Fix

The three one-time fields were replaced with provider-backed getters using
`ref.read`.

`build()` continues to `ref.watch` the same providers, preserving Riverpod's
existing dependency graph and rebuild behavior. Library methods continue to
use the current repository, clock, and ID factory through the same private
member names.

No exception was suppressed. No functionality was removed. The notifier can
now rebuild repeatedly without assigning an already-initialized field.

## Regression Coverage

A controller regression test now:

1. opens and refreshes the Library;
2. invalidates a watched dependency;
3. waits for Riverpod to rebuild;
4. confirms Riverpod retained the same `LibraryController` instance;
5. confirms the document remains visible; and
6. refreshes the Library again and confirms the ready state.

This directly exercises the lifecycle path that previously raised
`LateInitializationError`.

## Files Changed

- `lib/features/library/presentation/providers/library_provider.dart`
  - made Library dependencies safe across repeated Riverpod builds;
- `test/features/library/library_controller_test.dart`
  - added the watched-dependency rebuild regression test; and
- `CRITICAL_BUGFIX_REPORT.md`
  - records the cause, scope, and validation.

No OCR, Premium, Billing, security, scanner, Android, asset, branding, routing,
theme, or UI file was changed.

## Validation Results

### Targeted Verification

| Check | Result |
|---|---|
| Library watched-dependency rebuild | PASS |
| Same notifier instance survives rebuild | PASS |
| Library refresh after rebuild | PASS |
| Documents remain visible after rebuild | PASS |
| Scanner initialization and live detection coordination | PASS |
| Manual-crop and session handoff logic | PASS |
| Ordered multi-page scan completion | PASS |
| Interrupted scan recovery | PASS |
| Library initial-route reopening | PASS |
| Existing navigation/back-stack checks | PASS |
| Focused scanner, Library, and app tests | PASS — 14/14 |

The Samsung device was not connected to this validation environment, so the
final physical-device reproduction sequence must be repeated on that handset.
The exact failing Riverpod lifecycle path is covered by the new automated
regression test.

### Required Commands

| Command | Result |
|---|---|
| `flutter analyze` | PASS — no issues found |
| `flutter test --concurrency=1 --reporter compact` | PASS — 116/116 tests |
| `flutter build apk --release` | PASS |

An earlier parallel test run encountered an unrelated Windows temporary-folder
cleanup race in the encrypted-backup cancellation fixture. That test passed
immediately when rerun independently, and the complete serial suite then
passed 116/116 without any security-code or test change.

The release build emitted only existing non-blocking future-toolchain warnings
for `cryptography_flutter` Kotlin migration and Java 8 source/target metadata.

## Release APK

| Property | Value |
|---|---|
| Path | `build/app/outputs/flutter-apk/app-release.apk` |
| Size | 212,385,148 bytes |
| SHA-256 | `3B66C8797B907DA5D87630936C916B83E246FC7FA98F951AE26512A6CCB69E6F` |

## Resolution Confirmation

The reported crash is resolved in the codebase.

`LibraryController.build()` no longer writes to one-time dependency fields.
Repeated Riverpod builds on the same controller instance complete without
`LateInitializationError`, Library data remains available, and subsequent
refreshes succeed.

The fix preserves the existing architecture, repository behavior, reactive
provider relationships, scanning flow, and user interface.
