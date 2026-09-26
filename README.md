# Patram · पत्रम्

**Scan. Preserve. Share.**

A fresh native Android foundation for `in.patram.app`. Created in this repository
from scratch; no previous Patram project is imported or required.

## Build

- Android Studio with **JDK 17 or 21** (this environment uses its bundled JDK 21).
- Android SDK **36**, Build Tools **36.0.0**. Minimum device: **Android 6 / API 23**.
- Gradle **9.1.0**, Android Gradle Plugin **9.0.1**, Kotlin **2.2.20**.
- Stable Compose BOM **2026.02.00**; all versions are pinned in
  `gradle/libs.versions.toml`. The toolchain reuses the installed SDK and Gradle.
- Set the SDK location in untracked `local.properties` or `ANDROID_HOME`.

Windows PowerShell:

```powershell
# Adjust this to your installed JDK if JAVA_HOME is not already configured.
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio1\jbr'
.\gradlew.bat :app:assembleDebug
```

macOS / Linux:

```sh
./gradlew :app:assembleDebug
```

Debug output: `app/build/outputs/apk/debug/app-debug.apk`.

No machine-specific JDK path or signing key is committed. The wrapper distribution
is pinned by SHA-256. On a new machine, Gradle resolves dependencies from Google
Maven, Maven Central and the Gradle Plugin Portal. AGP 9 uses built-in Kotlin;
do not additionally apply `org.jetbrains.kotlin.android`.

## Foundation behavior

- The launcher opens Home with the bilingual wordmark, document actions, search,
  Settings and an honest empty library.
- Search expands from the toolbar, filters document titles through the ViewModel,
  and saves its query/open state using `SavedStateHandle`. Back closes search.
- Scan opens an explicitly unfinished scanner screen. Import opens an explanatory
  dialog. Neither requests permissions nor accesses a camera or gallery.
- Settings displays the app version and describes the current system-driven theme.
- Light/dark colors follow the device; system bars, cutouts and keyboard insets are
  handled. Content scrolls on small windows and at enlarged font sizes.
- Editor and viewer destinations are safe placeholders. There are no fabricated
  documents or controls implying implemented editing, viewing or export.

## Architecture

One `app` Gradle module, with logical feature packages under `in.patram.app`:

| Package | Responsibility |
| --- | --- |
| `core` | Small application-scoped dependency container |
| `navigation` | Destination definitions and Navigation Compose graph |
| `ui/home` | Stateless screen components, route, immutable value state and ViewModel |
| `ui/theme`, `ui/components` | Brand theme and shared presentation components |
| `ui/settings` | Foundation settings information |
| `documents` | Document metadata, repository contract, editor/viewer placeholders |
| `data/documents` | Empty repository binding for this phase |
| `data/local` | Documented Room integration boundary |
| `scanner` | Explicitly unfinished scanner destination |
| `pdf`, `ocr`, `smartid` | Reserved boundaries documented for later phases |

`MainActivity` only configures edge-to-edge and hosts Compose. `PatramApplication`
owns `AppContainer`. The navigation entry owns `HomeViewModel`; it combines a
repository Flow with saved search state into a read-only `StateFlow<HomeUiState>`.
`HomeRoute` collects with `collectAsStateWithLifecycle`. UI emits actions rather
than doing document work. Read-only document snapshots never expose mutable data.

Room runtime is prepared, but no database is opened. See
`app/src/main/java/in/patram/app/data/local/README.md` for the future DAO/entity,
schema export and migration boundary. Add document-ID navigation arguments when
real documents exist; the current internal placeholder routes do not accept files.

## Scope and release preparation

Intentionally deferred: scanning/camera, gallery import, OpenCV, OCR, PDFs, document
storage/editing/viewing, subscriptions, Smart ID and cloud services. No related
permissions or SDKs are added. PDF/OCR/Smart ID packages contain documentation only.

The simple launcher mark has legacy, adaptive and monochrome resources. Replace
`ic_launcher_foreground.xml`, `ic_launcher_monochrome.xml`, legacy mipmaps and
`launcher_background` when final branding is available.

Release builds enable R8 and resource shrinking. Signing credentials, Play listing,
privacy policy, release bundle validation and final artwork belong to the eventual
release phase. Backup/transfer of future document data is excluded until an explicit
storage/backup design exists. This foundation has no network permission or analytics.

## Manual phone check

No emulator or device installation is part of the initial build workflow.

1. Install the debug APK and launch Patram; verify the Home wordmark and empty state.
2. Tap Scan, verify the availability notice and return using toolbar/system Back.
3. Tap Import, dismiss its notice with both Got it and Back; verify no picker opens.
4. Open search, type/clear a query, rotate, then use Back to close search.
5. Open Settings and verify the version and appearance description.
6. Toggle the device light/dark setting; check Home, dialogs and system-bar contrast.
7. Check gesture/three-button navigation, landscape, large text and TalkBack labels.

Android Studio previews cover light, dark and enlarged-text Home layouts. Runtime
launch and visual behavior require the owner's real-phone validation.

Toolchain reference: [AGP 9.0 compatibility](https://developer.android.com/build/releases/agp-9-0-0-release-notes).
