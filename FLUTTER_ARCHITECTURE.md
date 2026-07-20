# Flutter Engineering Architecture — Patram (पत्रम्)

**Architecture Version:** 1.0  
**Date:** 17 July 2026  
**Status:** Production engineering standard for the Android MVP  
**Technology:** Flutter application  
**Authority:** [Product Constitution v1.1](./PRODUCT_CONSTITUTION.md), [Product Principles v1.0](./PRODUCT_PRINCIPLES.md), [PRD v1.1](./PRODUCT_REQUIREMENTS_DOCUMENT.md), and [System Architecture v1.0](./SYSTEM_ARCHITECTURE.md), all frozen for this architecture

## Document Purpose

This document defines only the engineering architecture of the Patram Flutter application. It translates the frozen system boundaries into project organization, framework rules, dependency direction, state ownership, quality gates, and maintenance practices intended to remain workable for at least five years.

It does not define new product behavior, visual design, backend systems, or application code. Where a Flutter convention conflicts with a frozen Patram requirement, the frozen requirement wins.

## Binding Flutter Decisions

1. Patram is a single Android Flutter application and a feature-first modular monolith. No other Flutter platform target ships in v1.
2. Domain and application layers are pure Dart. Flutter, Riverpod, GoRouter, plugins, database drivers, and Android types stay outside them.
3. Riverpod is the only application state-management and dependency-composition framework. No second state manager or service locator is allowed.
4. GoRouter is the only application router. Patram uses one shallow navigation stack and no shell or bottom-navigation architecture.
5. Durable workflow and document state live in repositories, never in Riverpod memory, widget state, route extras, or restoration buckets alone.
6. The Flutter UI isolate does not perform full-resolution image processing, OCR, PDF generation, archive cryptography, index rebuilds, or large migrations.
7. Flutter feature code never accesses storage, camera, OCR, cryptography, Keystore, permissions, platform channels, or system document providers directly.
8. No distribution build may contain `android.permission.INTERNET`, broad media permission, all-files permission, a remote telemetry SDK, or a runtime model downloader.
9. Generated or third-party code is not trusted by default. It is contained behind adapters and held to the same privacy, performance, accessibility, and maintenance standards as Patram-owned code.
10. Simplicity is enforced structurally: no speculative packages, generic frameworks, remote abstractions, sync engine, account layer, monetization layer, or alternate platform scaffold ships for possible future use.

---

## 1. Flutter Version Strategy

### 1.1 Baseline

The baseline release train for architecture adoption is **Flutter 3.44 stable**, the current stable documentation baseline on 17 July 2026. Flutter's published 2026 release schedule places the next stable train, 3.47, in August 2026. Patram must use the newest patched 3.44.x release that passes the adoption gate, then record its exact SDK version and Flutter Git revision before implementation begins. Flutter stable releases and bundled Dart versions are tracked through the official [Flutter SDK archive](https://docs.flutter.dev/install/archive).

The Dart SDK is the version bundled with the pinned Flutter SDK. Patram must never install, upgrade, or pin Dart independently of Flutter.

### 1.2 Pinning

- The exact Flutter version—not `stable`, `latest`, or a floating channel—is recorded in a repository-owned toolchain version file.
- Local development, CI, benchmark machines, and release builds use the same pinned SDK revision.
- The application commits `pubspec.lock`; identical source revisions must resolve identical Dart packages.
- Android Gradle Plugin, Gradle wrapper, Kotlin, Java, NDK where required, compile SDK, and build tools are pinned as one tested Android toolchain matrix.
- A release artifact records Flutter, Dart, Android toolchain, direct dependency, lockfile, and source revisions in build provenance.
- Beta, main, dev snapshots, unpublished Flutter forks, and local SDK patches are prohibited in production.

### 1.3 Upgrade cadence

| Change | Normal handling | Maximum delay without a documented exception |
|---|---|---:|
| Critical security fix | Dedicated upgrade PR and expedited full security/regression gate | 72 hours after a supported fix is available |
| Flutter stable patch | Adopt after focused framework, plugin, size, and benchmark checks | 30 days |
| Flutter stable feature train | Adopt after a minimum 14-day ecosystem observation period and full migration review | One stable train |
| Dart language/formatter change bundled with Flutter | Adopt with the Flutter train; keep formatting changes isolated | Same as Flutter train |
| Android build-tool or target-API change | Dedicated infrastructure PR with signed release build validation | Before Play compliance deadline, with at least one release cycle of margin |

No tool automatically upgrades the SDK on `main`. Automated tooling may open a proposal; a person owns adoption and rollback.

### 1.4 Upgrade gate

A Flutter upgrade is complete only when:

- framework and Dart migration notes are reviewed;
- formatting and generated-output changes are isolated from behavioral changes;
- `flutter analyze`, all automated tests, localization generation, and production AAB creation pass;
- merged Android manifests still contain no forbidden permission;
- release size, cold start, memory, OCR, export, backup, and restore budgets show no unapproved regression;
- TalkBack, 200% text scaling, system back, predictive back, process recreation, and device authentication pass on supported Android versions;
- all plugins compile against Android 10 through 16 and still work without Google Play services where required; and
- a rollback point and any irreversible storage migration consequence are documented.

### 1.5 Five-year maintenance rule

Patram remains on a supported Flutter stable line and does not accumulate more than one stable-train debt. If an upgrade is blocked, the blocker, security exposure, Play-policy impact, owner, and removal date are recorded. Long-lived forks of Flutter or abandoned plugins are not acceptable maintenance strategies.

## 2. Project Structure

Patram begins as one Flutter application repository. It must not become a multi-package workspace until a proven ownership or build-isolation problem justifies the additional release and dependency overhead.

```text
patram/
├── android/                     # Android host, manifests, Gradle, native adapters
├── assets/                      # Shipped fonts, icons, and non-sensitive static assets
├── docs/
│   └── adr/                     # Engineering Architecture Decision Records
├── integration_test/            # End-to-end Flutter tests
├── lib/
│   ├── main.dart                # Minimal production entry point
│   ├── bootstrap/               # Startup, zones, ProviderScope, dependency assembly
│   ├── app/                     # App shell, routing, theme, localization, app-wide DI
│   ├── contracts/               # Stable cross-feature identifiers and contracts
│   ├── features/                # User-outcome modules
│   ├── foundation/              # Small dependency-free shared primitives
│   ├── infrastructure/          # Shared storage and capability adapters
│   └── l10n/                    # English/Hindi ARB sources and generated localization output
├── test/                        # Tests mirroring lib/
├── test_support/                # Fakes, builders, fixtures, and contract-test suites
├── tool/                        # Repository-owned CI, audit, benchmark, and maintenance tasks
├── analysis_options.yaml        # Analyzer and lint policy
├── l10n.yaml                    # Flutter localization generation policy
├── pubspec.yaml                 # Direct dependency and SDK constraints
├── pubspec.lock                 # Exact resolved application dependency graph
└── README.md                    # Reproducible environment and contribution entry point
```

### Root rules

- Only `android/` is retained as a shipping platform directory. iOS, web, Windows, macOS, and Linux scaffolds are removed rather than left to decay or imply support.
- `main.dart` contains bootstrap delegation only. It does not contain feature wiring or UI decisions.
- Large OCR corpora and benchmark captures are not production assets. Their immutable manifests and hashes may live in the repository; the licensed corpus lives in a controlled test artifact store or dedicated test-data repository.
- Secrets, signing material, Play credentials, recovery passphrases, real documents, personal test data, and developer machine paths never enter source control.
- `tool/` tasks are callable locally and in CI. The CI provider must remain a thin scheduler, not the only place where release logic exists.
- Architecture decisions that change a frozen boundary require the appropriate product/system review. Engineering choices within those boundaries use ADRs in `docs/adr/`.

## 3. Feature-First Folder Structure

Feature folders follow the user outcomes and module boundaries already frozen in System Architecture v1.0. They are not one folder per screen and not one folder per technical concern.

```text
lib/features/
├── onboarding/
├── access_control/
├── digitization/
├── library/
├── document_viewer/
├── document_lifecycle/
├── pdf_export/
├── encrypted_continuity/
└── settings/
```

Each feature uses only the layers it genuinely needs, but layer names and responsibilities remain consistent:

```text
feature_name/
├── domain/
│   ├── entities/
│   ├── value_objects/
│   └── policies/
├── application/
│   ├── use_cases/
│   ├── ports/
│   └── read_models/
├── data/
│   ├── repositories/
│   ├── mappers/
│   └── data_sources/
└── presentation/
    ├── screens/
    ├── widgets/
    ├── state/
    └── providers/
```

Empty ceremonial folders are not created. A feature without owned domain rules may depend on a contract and contain only application and presentation code.

### Feature ownership

| Feature | Flutter responsibility | Does not own |
|---|---|---|
| `onboarding` | First-run presentation and backup-strategy/language/lock decisions | Backup cryptography, vault writes, system-provider implementation |
| `access_control` | Locked-state presentation, session controller, auth intent | Biometric SDK details, raw keys, document reads |
| `digitization` | Capture-to-save workflow state, page review, OCR review, title review | Saved search, remote AI, direct camera/OCR/storage calls |
| `library` | Library query, search interaction, results and snippets | Authoritative writes, index implementation, search history |
| `document_viewer` | Read-only page viewing, zoom, title-change intent, action entry points | Page/OCR editing, export implementation, lifecycle persistence |
| `document_lifecycle` | Trash, restore, purge, and Erase All presentation/use cases | External-copy deletion, forensic-erasure claims |
| `pdf_export` | One-document export orchestration and UI state | Broad file access, remote upload, backup archives |
| `encrypted_continuity` | Manual backup/restore orchestration and status | Sync, automatic backup, provider accounts, passphrase persistence |
| `settings` | MVP settings presentation and control intents | A second source of configuration truth, feature internals |

### Cross-feature rules

- A feature must not import another feature's `presentation/` or `data/` directory.
- Cross-feature communication uses stable identifiers, immutable read contracts, or application ports in `lib/contracts/`.
- `contracts/` remains small and Flutter-free. It is not a dumping ground for shared models.
- Shared technical adapters belong in `infrastructure/`; shared dependency-free semantics belong in `foundation/`.
- A type moves to `contracts/` or `foundation/` only after at least two real owners need the same meaning. Anticipated reuse is not enough.
- Broad barrel files that export an entire feature are prohibited because they hide dependencies and cycles. Public contracts are exported explicitly.

## 4. Clean Architecture Layers

Patram uses four practical Clean Architecture layers inside each feature, plus an outer composition and adapter boundary.

### 4.1 Domain

Domain contains entities, value objects, invariants, state transitions, and policies expressed in pure Dart.

Domain may depend on:

- Dart core libraries with no I/O;
- `foundation/` primitives that are themselves pure Dart; and
- narrowly scoped contracts.

Domain must not import Flutter, Riverpod, GoRouter, plugins, database packages, serialization frameworks, platform channels, dates from global clocks, random globals, or filesystem paths.

### 4.2 Application

Application contains use cases, workflow coordination, capability ports, commands, read models, cancellation semantics, and transaction intent. It translates a user outcome into ordered domain and repository work.

Application:

- is pure Dart;
- owns no widgets or provider types;
- depends inward on domain and contracts;
- defines repository and capability interfaces where the use case needs them; and
- returns typed outcomes rather than plugin exceptions.

### 4.3 Data

Data implements application ports and maps between domain/application types and storage or plugin representations. Feature-specific repository implementations, mappers, and data sources live here. Shared adapters such as the Vault or OCR driver live under `infrastructure/` and are composed into data implementations.

Data may depend on application, domain, infrastructure interfaces, and vetted packages. It must not contain widget behavior, user-facing copy, or policy that belongs to the application/domain layers.

### 4.4 Presentation

Presentation contains Flutter screens, widgets, Riverpod providers/controllers, immutable view state, focus/semantics behavior, and localized mapping of typed outcomes.

Presentation:

- depends on application use cases and presentation-safe contracts;
- does not import concrete repositories, database drivers, plugins, or platform channels;
- contains no storage transactions or domain invariant logic; and
- treats navigation and one-time UI effects separately from durable state.

### 4.5 Composition and infrastructure

`bootstrap/` and `app/` are the composition boundary. They may know concrete adapters to bind them to inward-facing interfaces. `infrastructure/` contains shared implementations for persistence, search, capture, imaging, OCR, cryptography, PDF, backup archives, and Android capabilities.

### Allowed dependency graph

```mermaid
flowchart LR
    P["Presentation"] --> A["Application"]
    A --> D["Domain"]
    P --> C["Stable contracts"]
    A --> C
    D --> F["Pure foundation"]
    DATA["Data / infrastructure adapters"] --> A
    DATA --> D
    BOOT["Bootstrap / composition"] --> P
    BOOT --> DATA
```

Dependencies that point from domain/application toward Flutter or infrastructure are architecture violations.

## 5. Riverpod Architecture

The baseline Riverpod train is **flutter_riverpod 3.3.x**; the exact adopted patch is locked in `pubspec.lock`. Riverpod 3.3.2 is the current package release at this architecture date ([package reference](https://pub.dev/packages/flutter_riverpod)).

### 5.1 Role

Riverpod has two roles only:

1. compose dependencies at the Flutter boundary; and
2. expose presentation state and user intents to widgets.

Riverpod is not a database, workflow journal, event bus, domain layer, or replacement for repositories.

### 5.2 Root scope

- The app has one production `ProviderScope` created during bootstrap.
- Overrides at the root bind abstract repositories and capability ports to production adapters.
- Tests create isolated `ProviderContainer` or scoped widget trees with explicit fakes.
- Nested scopes are allowed only for deliberate test overrides or genuinely independent subtree lifetime. They are not used to hide global dependencies.

### 5.3 Provider categories

| Category | Location | Lifetime | Purpose |
|---|---|---|---|
| Platform/adapter provider | `app/di/` | App lifetime | Expose a concrete adapter privately |
| Port/repository provider | `app/di/` | App lifetime | Expose an inward interface implemented by an adapter |
| Use-case provider | Feature `presentation/providers/` or `app/di/` | Usually app lifetime and stateless | Construct one application action from ports |
| Feature controller | Feature `presentation/providers/` | Route/screen lifetime by default | Own presentation state and accept user intents |
| Read-only query provider | Feature `presentation/providers/` | Auto-disposed unless evidence requires caching | Expose library, document, storage, or settings views |
| Derived presentation provider | Feature `presentation/providers/` | Auto-disposed | Compute small view-specific values without I/O |

Concrete adapter providers remain private to composition. Widgets see feature controllers and read models, not database, OCR, camera, crypto, or filesystem objects.

### 5.4 Provider implementation policy

- New mutable feature state uses Riverpod `Notifier` or `AsyncNotifier`, not legacy `StateNotifierProvider`, `StateProvider`, or `ChangeNotifier` patterns.
- Read-only synchronous dependencies use `Provider`; one-shot asynchronous reads may use `FutureProvider`; genuinely changing local sources may use `StreamProvider`.
- Riverpod's experimental persistence and mutation APIs are prohibited in v1. Durable state follows the frozen Vault/repository architecture.
- Manual provider declarations are the default. Riverpod code generation is optional and is not introduced solely for Riverpod; the official Riverpod guidance notes that code generation is most justified when a project already uses a general build-generation pipeline ([Riverpod code-generation guidance](https://riverpod.dev/docs/concepts/about_code_generation)).
- A future switch to generated providers requires one project-wide ADR, measurable benefit, deterministic CI generation, and no mixture of competing conventions within one feature.
- Providers are declared near their owner. A single global providers file is prohibited.

### 5.5 Lifetime rules

- `autoDispose` is the default for screen, document-id, search-query, and workflow-presentation providers.
- `keepAlive` requires a written reason. Valid v1 examples are the router, active authorization session, Vault connection owner, locale/settings source, and immutable app metadata.
- Disposing a controller must not discard user work. Draft edits are checkpointed through repositories before provider memory is considered disposable.
- Family/provider parameters are immutable value objects with stable equality, usually identifiers—not page bytes, mutable collections, plugin handles, or entire domain aggregates.
- Controllers cancel owned work when disposed, but cancellation must pass through application semantics so a draft remains recoverable.

### 5.6 Widget consumption rules

- Use `ref.watch` to render state, `ref.read` for an explicit user intent, and `ref.listen` for one-time presentation effects such as navigation or a system-surface launch.
- Use `select` only when profiling or obvious high-frequency state proves that narrower rebuilds matter; do not fragment providers to chase theoretical rebuilds.
- A widget must not call a repository, use case, or plugin directly.
- Provider state is immutable. Mutations occur through named controller intents.
- Provider observers may record provider type and lifecycle in development, but never stringify state because state can contain document content.
- Automatic retry is disabled for operations where repetition could duplicate capture, save, deletion, export, backup, or restore. Retry is an application decision and usually user-initiated.

## 6. GoRouter Navigation

The baseline router train is **go_router 17.3.x**; the exact adopted patch is locked. GoRouter 17.3.0 is the current Flutter-team release at this architecture date and supports declarative routing, redirection, error handling, and restoration ([official package page](https://pub.dev/packages/go_router)).

### 6.1 Router shape

- Patram has one GoRouter instance and one root navigator.
- There is no `ShellRoute`, `StatefulShellRoute`, nested tab navigator, bottom-navigation scaffold, or parallel navigation branch in v1.
- The router instance is composed once. Authentication or onboarding changes notify routing policy without rebuilding the router and losing navigation state.
- Route paths and names are centralized in `app/routing/`. Screens never embed string paths.
- A small typed navigation facade accepts identifiers/value objects and performs path encoding/decoding at the router boundary.

### 6.2 Route inventory

| Route | Product surface | Notes |
|---|---|---|
| `/welcome` | Welcome & Privacy | First-run only; restore action launches a system surface |
| `/locked` | Locked State | Reveals no document metadata |
| `/library` | Library and search | Home route after readiness and authorization |
| `/scan` | Capture → Page Review → OCR → Text Review → Title | One durable workflow route with internally controlled phases; not five independent routes |
| `/document/:documentId` | Document Viewer | Identifier is validated; content loads only after authorization |
| `/trash` | Trash | Secondary route from Library |
| `/settings` | Settings & Privacy | Backup and external links launch system surfaces |

Android authentication, camera permission, Create/Open Document, Sharesheet, browser, and system settings are system surfaces—not GoRouter routes.

### 6.3 Redirect priority

Routing policy is evaluated in this order:

1. If first-run setup is incomplete, allow only Welcome & Privacy and required system-surface returns.
2. If app lock requires authentication, route to Locked State before resolving any content-bearing route.
3. If the requested document route is invalid, deleted, trashed where disallowed, or unavailable, return a sanitized route outcome without revealing prior content.
4. Otherwise, preserve the requested safe route or return to Library.

Redirects read small authorization/readiness states only. They must not perform database migrations, OCR, archive validation, or long asynchronous workflows.

### 6.4 Route-state rules

- Durable scan state is addressed through the active draft repository, not serialized into route query parameters or GoRouter `extra`.
- Required route data uses validated path identifiers. `extra` may carry only optional ephemeral presentation hints that are safe to lose.
- GoRouter restoration may restore a safe navigation stack, but it is never the recovery mechanism for captured pages or text edits.
- Deep links into documents are disabled in v1. Unknown external locations resolve to the safe launch policy, never directly to content.
- Route error pages use stable localized messages and non-content error codes; raw exceptions and paths are not displayed.
- GoRouter diagnostics are disabled in release builds because route state can reveal document identifiers or workflow phase.

### 6.5 Back behavior

- System Back follows the shallow stack and predictive-back expectations on supported Android versions.
- Leaving `/scan` delegates to the digitization workflow, which decides whether work can leave safely or requires a keep/discard decision.
- Navigation never owns discard logic. It requests an application decision and proceeds only after a safe outcome.
- Locking suspends the current safe destination; successful authentication may return to it, but failed authentication remains on Locked State.

## 7. Dependency Injection

Riverpod is Patram's dependency-injection mechanism. A second container such as GetIt, injectable, or a custom service locator is prohibited.

### 7.1 Composition root

Bootstrap proceeds in explicit phases:

1. install sanitized Flutter/platform error boundaries;
2. load non-content environment and build metadata;
3. initialize the minimal Android and cryptographic prerequisites;
4. create production adapter bindings;
5. create the root ProviderScope with overrides; and
6. render the app shell, which resolves readiness, migration, and lock state.

Heavy migrations and recovery may show a bounded startup state; they do not block before Flutter can present honest feedback longer than necessary.

### 7.2 Binding rules

- Interfaces are declared inward, near the application need. Implementations live outward.
- A production provider exposes an interface type, not a concrete plugin or adapter type.
- Constructor injection is used inside pure Dart application/data code. Riverpod reads happen only in provider factories and presentation controllers.
- `BuildContext` is never used to locate dependencies.
- Static mutable singletons, global database handles, and global plugin instances are prohibited. App-lifetime resources are owned and disposed by app-lifetime providers.
- Platform channel names, method names, and plugin objects remain inside the relevant infrastructure adapter.
- Dependency cycles fail architecture checks. No late initialization is used to conceal a cycle.

### 7.3 Test overrides

Every external capability has an in-memory or deterministic fake at its port boundary. Tests override ports, clocks, randomness, capacity, authorization, OCR outcomes, and system destinations without initializing Android plugins. Mocks are reserved for verifying narrow interaction contracts; behavior-oriented fakes are preferred.

## 8. State Management Rules

### 8.1 State categories

| State type | Owner | Examples | Persistence rule |
|---|---|---|---|
| **Authoritative durable state** | Repository/Vault | Saved documents, reviewed text, title, lifecycle, collection revision | Transactional encrypted persistence |
| **Recoverable workflow state** | Draft repository | Captures, image review, OCR progress/results, text edits, title phase | Encrypted checkpoints at safe transitions |
| **Security state** | Access-control application boundary | Locked/unlocked session, timeout | Memory plus Keystore/system authority; fail closed |
| **Derived persistent state** | Search/thumbnail adapters | Search index, snippets, thumbnails | Rebuildable and encrypted at rest |
| **Presentation state** | Riverpod controller | Loading, selected page, validation message, progress view | Reconstructible; not authoritative |
| **Ephemeral widget state** | Widget | Focus, animation, text selection, scroll position | Widget/restoration state only when safe |

### 8.2 Mutation rules

- Every user mutation is an application use case with one owner and a typed terminal outcome.
- UI optimism is allowed only for reversible, low-risk state where rollback is unambiguous. Save, delete, Erase All, backup, restore, authentication, and export completion are never declared successful before the application confirms them.
- Controllers ignore or reject duplicate destructive intents while an operation is active.
- Long-running state includes determinate progress where possible, cancellation availability, the last safe phase, and a stable operation identifier—not content.
- After a successful mutation, affected query providers are invalidated explicitly. The mutation controller does not directly edit several unrelated caches.
- Search-query state is ephemeral and never persisted or logged.
- Text field controllers remain presentation objects. Reviewed OCR text is checkpointed through the draft use case and can be restored independently of the widget.
- No asynchronous callback mutates disposed provider or widget state. Cancellation and mounted checks are mandatory at boundaries.

### 8.3 View-state rules

- Each screen has one coherent immutable view state or a small set of orthogonal read states.
- Loading, content, empty, recoverable, partial, and failure states are explicit; `null` does not encode a business state.
- `AsyncValue` may represent transport/loading mechanics inside presentation, but typed Patram failures determine user meaning and recovery.
- One-time effects are not stored as booleans in durable view state. They travel through bounded presentation-effect handling and remain safe if not delivered.
- Domain entities are not mutated for view convenience. Presentation mapping creates view-specific values.

## 9. Error Handling Strategy

### 9.1 Error types

Patram distinguishes:

- **Domain violations:** an attempted transition is invalid.
- **User-decision outcomes:** permission denied, authentication cancelled, destination cancelled, discard declined.
- **Correctable input failures:** invalid crop, missing pages, passphrase mismatch, unsupported title-to-filename result.
- **Transient capability failures:** camera, OCR, provider, or platform temporarily unavailable.
- **Resource failures:** insufficient storage, memory pressure, thermal limit, maximum page count.
- **Integrity/security failures:** ciphertext authentication failure, wrong passphrase, tampered archive, corrupted staged asset.
- **Compatibility failures:** unsupported archive/schema version or device capability.
- **Unexpected defects:** broken invariant or unclassified implementation failure.

Cancellation is a first-class outcome, not an error and not success.

### 9.2 Boundary policy

- Plugins, platform channels, database drivers, and libraries may throw. Their adapters catch only known boundary exceptions and translate them to typed failures.
- Domain and application APIs do not expose plugin exception classes, stack traces, platform error maps, or untyped strings.
- Unknown exceptions propagate to the application/global boundary after state preservation; they are not silently converted to “something went wrong” inside a low-level adapter.
- The UI maps failure codes to localized, consequence-specific messages and useful actions.
- Security and integrity ambiguity fails closed. The system does not retry decryption with weaker settings, partially restore, or treat corrupt content as empty.
- Retrying a mutation is permitted only when idempotency or the operation journal makes repetition safe.

### 9.3 Global handling

Bootstrap installs Flutter framework, platform-dispatcher, and isolated-worker error handlers. Global handlers:

- sanitize before logging;
- preserve any journaled/draft state already committed;
- prevent raw technical content from reaching the screen;
- produce a stable non-content support code; and
- allow a controlled recovery surface when continued operation is safe.

A global catch is a final containment boundary, not a substitute for feature-level error design.

### 9.4 User-facing behavior

Every error presentation answers:

1. What did not complete?
2. What user work remains safe?
3. What can the user do next?
4. Is retry safe?

Messages never blame the user, overstate security, reveal filenames/paths/content, or claim provider transfer success Patram cannot verify.

## 10. Logging Strategy

### 10.1 Principles

- Patram has no remote logging, analytics, crash-reporting, or telemetry SDK in v1.
- Production logging is a narrow diagnostic capability, not an event stream.
- Document content and user behavior are unloggable by design.
- A log statement that would be unsafe with real document data must not rely only on developer discipline; the logger API accepts approved fields and stable codes rather than arbitrary objects.

### 10.2 Levels and environments

| Level | Debug/profile | Production |
|---|---|---|
| Trace/debug | Local developer diagnostics; sanitized | Compiled out or disabled |
| Info | Lifecycle and benchmark checkpoints; sanitized | Minimal app lifecycle only when needed |
| Warning | Recoverable technical condition | Stable code plus coarse technical context |
| Error/fatal | Sanitized exception category and stack in controlled development | Stable code; stack retained only in bounded local process memory if safe |

Production has no persistent general-purpose log file and no automatic log export feature. Android log output is minimal and non-content.

### 10.3 Forbidden log fields

Never log:

- document images, OCR/reviewed text, titles, snippets, filenames, search queries, document types, page contents, or clipboard data;
- passphrases, keys, nonces, salts, ciphertext, biometric outcomes beyond coarse success/cancel/fail, or provider URIs;
- full filesystem paths, platform-channel payloads, database rows, route parameters, serialized provider state, or archive manifests;
- persistent user/device identifiers or a history of user actions.

Allowed coarse context includes app/build version, stable error code, operation phase, supported-OS version, broad storage bucket, and benchmark device identifier when running an explicit benchmark.

### 10.4 Integration rules

- One `AppLogger` contract sits in `foundation/logging`; implementations are supplied at bootstrap.
- Feature code logs through stable operation/error codes, never by printing an object.
- Flutter error handlers and isolated workers use the same sanitizer.
- Riverpod observers may log provider names and lifecycle only in development, never values.
- GoRouter diagnostic logging is off in production.
- Lints and review reject `print`, `debugPrint`, direct `dart:developer` calls, and plugin logging outside the logging adapter.

## 11. Theme Architecture

### 11.1 Foundation

Patram uses Material 3 as the Android interaction foundation, then applies a small token system that expresses Patram's composed, warm, exact character without replacing native behavior.

Theme architecture has four levels:

1. **Primitive tokens:** raw color, spacing, radius, elevation, duration, and typography values.
2. **Semantic tokens:** surface, content, action, danger, success, warning, focus, disabled, divider, and privacy-sensitive roles.
3. **Component themes:** Material component configuration and Patram-owned reusable components.
4. **Feature composition:** screens consume semantic/component themes and never raw brand values.

### 11.2 Rules

- No feature widget hardcodes colors, text styles, elevation, animation durations, corner radii, or recurring spacing values.
- Color names describe meaning, not hue. Meaning never depends on color alone.
- Light and dark color schemes follow system brightness. v1 contains no manual theme chooser, consistent with the PRD.
- Contrast is verified for normal, disabled, focused, selected, error, and high-text-scale states in both schemes.
- Typography must render Latin, Devanagari, digits, currency symbols, and mixed-script content without clipping or fallback instability.
- Any bundled font is licensed, subset only without breaking Devanagari shaping, and included in the 40 MB download budget. System fallbacks remain explicit.
- Motion tokens respect reduced-motion settings. Decorative motion can be removed without changing meaning or workflow state.
- Theme extensions are used only for semantic values not represented by standard ThemeData. A parallel design-system framework is not created.
- Theme resolution is pure and synchronous; it performs no I/O and does not depend on feature providers.

### 11.3 Component ownership

Reusable components belong in `app/theme/components/` only when they encode a stable Patram-wide semantic contract such as primary action, destructive confirmation, progress, or privacy notice. Feature-specific compositions stay inside the feature. A generic component library is not built in advance.

## 12. Localization Architecture (English + Hindi)

### 12.1 Tooling

Patram uses Flutter's built-in `gen_l10n` workflow, `flutter_localizations`, ARB source files, and the `intl` facilities bundled through the pinned toolchain. Flutter documents ARB-based strongly typed generation and explicit output configuration in its [internationalization guidance](https://docs.flutter.dev/ui/internationalization).

```text
lib/l10n/
├── app_en.arb                   # Source-of-truth message catalog
├── app_hi.arb                   # Human-reviewed Hindi catalog
└── generated/                   # Tool-generated localization API; never hand-edited
```

### 12.2 Locale policy

- Supported locales are exactly `en` and `hi` for v1.
- English is the source catalog; Hindi must have a value for every production key.
- First run suggests the device locale when supported, then records the user's explicit choice.
- Unsupported device locales suggest English. There is no runtime machine translation.
- Locale changes update application chrome immediately and persist through the settings repository.
- User-authored titles and reviewed document text are never translated or passed through localization resources.

### 12.3 Message rules

- No user-visible string is embedded in Dart code, widget tests, native Android UI, exception text, or route configuration without localization ownership.
- ARB keys describe stable intent, not English phrasing or screen position.
- Messages include translator descriptions and placeholder meaning. Security, deletion, backup, OCR, and permission copy includes context and consequence.
- Sentences are not built by concatenating localized fragments. Plural, select, date, time, and number formatting use locale-aware messages.
- User data is passed only into declared placeholders and never becomes a localization key.
- Unicode is preserved end to end. Canonical normalization used for search does not rewrite displayed user text.
- Locale-sensitive dates and times use injected clock/time-zone services and locale formatters, not ad hoc patterns.

### 12.4 Quality gates

- `flutter gen-l10n` runs in CI, and generated output must be reproducible from committed ARB inputs.
- Missing, stale, duplicate, or unused critical keys fail CI.
- Every English/Hindi core flow and error state is covered by widget or integration tests at 100% and 200% text scale.
- A fluent Hindi reviewer approves meaning, tone, terminology, truncation, Devanagari shaping, and mixed-script layout before release.
- Test-only pseudo-locales may be generated to expose hardcoded strings and expansion problems; they never ship as supported languages.
- Native Android labels, permission rationale, app name, and store-facing strings remain consistent with Flutter-owned terminology.

## 13. Accessibility Architecture

Accessibility is a property of the primary implementation, not a separate mode or late QA pass.

### 13.1 Semantic structure

- Screens expose a logical heading, content, action, status, and navigation order.
- Interactive controls have roles, labels, values, states, and hints that describe consequence without duplicating visible text unnecessarily.
- Decorative imagery is excluded from semantics; document imagery receives contextual page identity without attempting to read private content aloud automatically.
- Dynamic progress, OCR failure, validation, save completion, backup freshness, and lock-state changes use deliberate live announcements with throttling so TalkBack is informative rather than noisy.
- Custom gestures always have a visible, focusable alternative.

### 13.2 Layout and input

- All actions meet the PRD 48 × 48 dp minimum target through the control or its semantic hit area.
- Core flows remain complete at 200% text scaling without clipped critical copy, hidden actions, or horizontal scrolling of ordinary interface text.
- Layouts are constraint-driven; fixed heights around translatable text are prohibited.
- Focus order follows reading and task order in English and Hindi.
- Keyboard/alternate-input focus remains visible even though phone touch is the primary input.
- Scanner guidance, warnings, and progress do not depend on color, sound, motion, or haptics alone.
- Reduced-motion preference removes nonessential movement and shortens necessary transitions without hiding state change.

### 13.3 Component contract

Every reusable component documents:

- semantic label/value/state ownership;
- text-scale behavior;
- minimum target and focus behavior;
- color/contrast roles;
- screen-reader announcement behavior; and
- reduced-motion behavior.

Accessibility semantics remain in presentation code; business decisions such as whether deletion is reversible remain in the application/domain layer.

### 13.4 Verification

- Widget tests use Flutter's accessibility guideline checks for target size, labels, and contrast where applicable; Flutter recommends these checks in its [accessibility testing guidance](https://docs.flutter.dev/ui/accessibility/accessibility-testing).
- Semantics-tree assertions cover all core actions and states.
- Integration tests complete the core loop with TalkBack expectations and 200% text scale.
- Manual release testing includes TalkBack on representative Android devices, system font size/display size changes, reduced motion, color-vision review, one-handed use, rotation/process recreation, and Hindi.
- An accessibility regression blocking a core outcome blocks release regardless of visual sign-off.

## 14. Storage Architecture

Flutter storage implements, but does not redefine, the frozen Vault, Draft, Search, Journal, Ephemeral, Preference, and External User Space zones in System Architecture v1.0.

### 14.1 Dart-facing boundary

- Features access storage only through application repository ports.
- Database, file, search, cryptographic, and system-URI types never cross into domain, application, or presentation.
- The production Vault implementation lives under `infrastructure/persistence/`; search under `infrastructure/search/`; cryptographic key operations under `infrastructure/security/`.
- Storage adapters return immutable domain/application records and typed failures.

### 14.2 Persistent stores

| Store | Flutter engineering treatment |
|---|---|
| Authoritative structured store | Encrypted transactional SQLite-compatible store with schema versioning and atomic document/lifecycle transactions |
| Search store | Encrypted local full-text index within the same transaction boundary where practical; derived and fully rebuildable |
| Encrypted asset store | App-private page and thumbnail files accessed as authenticated bounded streams |
| Draft store | Encrypted, checkpointed workflow records and page assets; excluded from Library/search |
| Operation journal | Minimal non-content transaction/recovery markers with idempotent reconciliation |
| Preferences | Only minimal settings; no document content, passphrase, raw key, search history, or provider account |
| Temporary area | App-private and short-lived; memory/streaming preferred; cleanup on completion, cancellation, startup, and expiry |

The exact database and encrypted-file packages are selected through the package policy and a security/performance ADR. No feature is coupled to a driver, so a package can be replaced without domain changes.

### 14.3 Concurrency and isolate policy

- The UI isolate may coordinate work and render bounded previews; it must not perform large reads/writes, full-resolution transforms, OCR, FTS rebuilds, PDF composition, archive cryptography, or large migrations.
- Storage uses a single transaction owner and serialized write discipline to prevent concurrent writers from violating collection revision or journal invariants.
- CPU-heavy Dart work uses a bounded long-lived worker isolate or a vetted native worker supplied by the adapter. Spawning an isolate per page is prohibited.
- Large images and archives move through encrypted files, streams, file descriptors, or transferable buffers. Repeated full-byte-array copies across isolates are prohibited.
- Worker messages contain operation identifiers and bounded metadata, not domain objects with unrelated content.
- Cancellation reaches the worker and is acknowledged at safe checkpoints within the PRD budget.

### 14.4 Transaction and recovery rules

- Repository methods that change authoritative state participate in an explicit unit-of-work/transaction boundary owned by the application use case.
- Document save stages encrypted assets, verifies them, publishes structured records/indexes atomically, and removes the draft only after reopen validation.
- Title change, Trash, restore, and visibility/index state commit together.
- Permanent deletion and Erase All use journaled, idempotent cleanup.
- Startup opens storage through migration and recovery coordinators before normal queries are available.
- A failed migration never falls back to creating an empty database over existing data.
- Index or thumbnail corruption triggers rebuild; it never deletes the authoritative document.
- Every schema, normalization, asset, and archive format has an independent explicit version.

### 14.5 Security rules

- Local encryption keys are opaque Android Keystore-backed handles exposed through the security adapter. Dart feature code never sees raw keys.
- Backup passphrases and derived keys are operation-scoped, never placed in Riverpod state, route state, logs, preferences, crash objects, or ordinary immutable models.
- SharedPreferences-like storage is prohibited for document content, sensitive metadata, grants requiring stronger protection, or secrets.
- Android automatic backup excludes the database, assets, drafts, indexes, preferences containing sensitive state, URI grants, and keys.
- No plaintext document copy is written to public storage. Unavoidable plaintext temporary material is app-private, minimized, and removed promptly.
- Production, benchmark, and any Play-distributed manifest is audited for absence of `INTERNET`, broad media, and all-files permission.

### 14.6 Capacity and performance

- Capacity is checked before scan, save, export, backup, restore, and migration using pessimistic working-space estimates.
- Reads are page-lazy; no query loads all full-resolution assets or the complete collection into memory.
- Library queries return bounded projections rather than document aggregates.
- Search is indexed; a linear scan of encrypted OCR text on each keystroke is prohibited.
- Search input is debounced only enough to avoid redundant local work while preserving the p95 budget and immediate feel.
- Storage measurements run against 25-page documents and the fixed 100-document / 500-page corpus on the PRD devices.

## 15. Repository Pattern

Repositories present domain/application semantics, not generic CRUD.

### 15.1 Repository boundaries

Expected roles include:

- Draft repository for checkpointed capture-to-save state.
- Document command repository for atomic save, title, lifecycle, and collection replacement operations.
- Document query repository for Library/viewer projections.
- Search repository for exact/partial local retrieval and index rebuild.
- Settings repository for minimal product settings.
- Backup-state repository for strategy, destination grant, revision, and freshness metadata.

These are roles, not mandated class counts. A single implementation may coordinate several stores while preserving separate interfaces.

### 15.2 Rules

- Repository interfaces are declared in the domain/application owner, not next to the database package.
- Repositories return domain entities, value objects, application read models, or typed results—never rows, maps, JSON, plugin objects, cursors, file paths, or raw byte arrays.
- Repositories do not navigate, localize, show dialogs, access Riverpod, or decide presentation recovery.
- Workflows spanning repositories are coordinated by application use cases and a transaction/unit-of-work port. Repositories must not call one another through hidden global dependencies.
- Command and query responsibilities remain distinct enough that the derived search store cannot become authoritative.
- Streams are used only for state that genuinely changes while observed. One-shot operations return one-shot results.
- Repository implementations map driver exceptions once at the boundary and preserve original non-content cause information for sanitized diagnostics.
- Generic `Repository<T>` and generic CRUD bases are prohibited; they erase domain transactions and encourage invalid operations.

### 15.3 Contract tests

Every production repository implementation must pass the same reusable contract suite as its in-memory fake where applicable. Contract tests cover transactionality, ordering, Unicode, cancellation, process interruption, low storage, index consistency, Trash visibility, migration, and absence of content in diagnostics.

## 16. Model Naming Rules

Names describe role and meaning. The suffix `Model` is prohibited when a more precise role exists.

| Role | Naming rule | Example form |
|---|---|---|
| Domain entity | Singular business noun | `Document`, `DocumentPage`, `Draft` |
| Value object | Meaningful noun, often with unit/identity | `DocumentId`, `PageNumber`, `ReviewedText`, `CollectionRevision` |
| Domain policy | Noun plus `Policy` when it embodies a variable rule | `RetentionPolicy` |
| Use case | Imperative verb plus business object | `SaveDocument`, `RestoreBackup`, `MoveDocumentToTrash` |
| Application command/input | Use-case noun plus `Command` or `Input` only when a named object is justified | `SaveDocumentCommand` |
| Read projection | Purpose plus `ReadModel`, `Summary`, or `Item` | `LibraryItem`, `SearchResult`, `DocumentSummary` |
| View state | Screen/flow name plus `ViewState` | `TextReviewViewState` |
| Presentation effect | Purpose plus `Effect` | `OpenSystemDestinationEffect` |
| Repository interface | Business noun plus `Repository`; no `I` prefix | `DocumentRepository` |
| Repository implementation | Storage/capability qualifier plus interface role | `LocalDocumentRepository` |
| External transport shape | Purpose plus `Dto` only at the data boundary | `ArchiveHeaderDto` |
| Database representation | Purpose plus `Record` | `DocumentRecord` |
| Platform-channel representation | Purpose plus `Payload` | `CaptureResultPayload` |
| Failure | Specific cause plus `Failure` under a stable category | `InsufficientStorageFailure` |
| Controller | Feature/screen purpose plus `Controller` | `DigitizationController` |
| Provider | Exposed value/owner plus `Provider` | `documentRepositoryProvider` |

### Model rules

- Domain and view-state models are immutable and non-null by default.
- Identifiers are typed value objects, not interchangeable strings or integers across the application boundary.
- Optionality means absence is valid and understood; it does not stand in for loading, failure, or “not initialized.”
- Boolean names read as predicates: `isLocked`, `hasReviewedText`, `canSave`.
- Collections expose immutable views and state ordering explicitly.
- Avoid vague names: `Data`, `Info`, `Object`, `ItemModel`, `Manager`, `Helper`, `Util`, and `Response` without a named boundary.
- Acronyms follow Dart style in identifiers; filenames remain lowercase snake_case.

## 17. File Naming Conventions

- Every Dart file uses lowercase snake_case and ends in `.dart`.
- Tests mirror the source name and end in `_test.dart`.
- Integration tests describe the user outcome and end in `_test.dart`.
- Generated files use the generator's conventional suffix and are never hand-edited.
- One primary public type or one cohesive sealed type family belongs in a file. Tiny private supporting types may remain with their owner.
- Filenames describe responsibility, not implementation history.

| Responsibility | Suffix/pattern |
|---|---|
| Screen | `_screen.dart` |
| Reusable feature widget | descriptive noun plus `.dart`; `_widget.dart` only if needed for clarity |
| Riverpod provider declarations | `_providers.dart` for a cohesive small group; otherwise `_provider.dart` |
| Riverpod controller | `_controller.dart` |
| View state | `_view_state.dart` |
| Use case | verb phrase such as `save_document.dart`; no redundant `_use_case` suffix required |
| Repository interface | `_repository.dart` |
| Repository implementation | qualified `_repository.dart` inside data/infrastructure |
| Mapper | `_mapper.dart` |
| Data source/driver | `_data_source.dart` or `_driver.dart` according to role |
| Failure taxonomy | `_failure.dart` |
| Platform adapter | `_adapter.dart` |
| Route declarations | `_routes.dart` |

Broad files such as `constants.dart`, `utils.dart`, `helpers.dart`, `common.dart`, `models.dart`, or `providers.dart` at application scope are prohibited.

## 18. Folder Naming Conventions

- Folders use lowercase snake_case.
- Names are nouns or stable capability names: `document_viewer`, `encrypted_continuity`, `image_processing`.
- Singular/plural use is consistent: feature names describe the capability; collections such as `entities`, `widgets`, and `use_cases` are plural.
- No folder is named `misc`, `temp`, `new`, `old`, `common`, `shared`, `helpers`, or `utils`.
- `foundation/` contains only stable cross-cutting primitives with no feature dependency. It is reviewed for growth at every release.
- `contracts/` contains only explicit inter-feature contracts. A feature-specific type stays in the feature.
- `infrastructure/` is organized by capability, not vendor name. Vendor-specific code is one private adapter within the capability folder.
- Folder depth should express a real boundary. Do not create a directory for a single file unless it establishes ownership or is expected to contain cohesive peers.
- Test folders mirror source folders so ownership and missing coverage are visible.

## 19. Code Style Guide

### 19.1 Automated style

- `dart format` from the pinned SDK is the only formatting authority. No manual alignment or competing formatter is allowed.
- `flutter analyze` runs with the Dart/Flutter core lint set plus Patram's stricter rules in `analysis_options.yaml`. Dart recommends using at least a curated core rule set and supports additional stable rules through the analyzer ([Dart linter guidance](https://dart.dev/tools/linter-rules)).
- Analyzer language modes enable strict casts, strict inference, and strict raw types.
- Warnings are CI failures. File-level ignores require an explanatory comment; project-wide ignores require an ADR.
- `dart fix` output is reviewed like authored code and never applied blindly across behavioral changes.

### 19.2 Required practices

- Prefer explicit, small public APIs and composition over inheritance.
- Domain/application functions are total where practical and return typed outcomes for expected failure.
- All asynchronous work is awaited, returned, or deliberately owned. Unawaited work requires an explicit rationale and cannot mutate user data invisibly.
- Do not retain `BuildContext` across an asynchronous gap.
- Avoid force unwraps and unsafe casts. Where an invariant makes one safe, assert or validate it at the boundary and document the reason.
- No mutable global state, hidden singleton, service locator, reflection-based wiring, or runtime dependency lookup.
- Widgets contain layout and interaction delegation, not business rules, repository calls, parsing, cryptography, or large transformations.
- Split widgets by semantic responsibility and rebuild boundary, not arbitrary line count.
- Use `const` when it improves allocation/rebuild behavior and remains readable.
- Use immutable collections/value objects at boundaries.
- Public architecture contracts and non-obvious security/recovery decisions receive concise documentation. Comments explain why, not restate syntax.
- TODOs include an owner/reference and removal condition; release-blocking security/data-integrity debt cannot be left as a TODO.

### 19.3 Imports

- Import groups are `dart:`, `package:flutter/` and external packages, then `package:patram/`.
- Cross-folder application imports use `package:patram/...`; relative parent traversal is prohibited.
- Files within one small leaf folder may use relative imports if it improves locality and cannot cross a layer boundary.
- Imports never reach another feature's private data/presentation implementation.
- Unused dependencies and imports fail CI.

### 19.4 Performance and privacy style

- Never perform synchronous file/database access or large decoding in `build`, provider constructors, or the UI isolate.
- Avoid rebuilding full page images or Library lists for small state changes; measure before adding memoization.
- Dispose controllers, focus nodes, streams, image resources, and platform handles through their owner.
- Do not stringify domain, repository, provider, route, or exception objects in logs.
- No user content appears in debug labels, keys, analytics-like events, test snapshots committed from real data, or exception messages.

## 20. Git Branching Strategy

Patram uses trunk-based development with a protected `main` branch.

### 20.1 Branches

- `main` is always buildable and is the only long-lived branch.
- Work uses short-lived branches, normally under two working days and always under one week unless explicitly approved.
- Branch prefixes are `feature/`, `fix/`, `refactor/`, `perf/`, `test/`, `docs/`, `build/`, `ci/`, `chore/`, `security/`, or `spike/`.
- Branch names use lowercase kebab-case and an issue/decision identifier when one exists.
- There is no permanent `develop`, `integration`, environment, or personal branch.

### 20.2 Merge policy

- All changes enter `main` through a pull request with passing required checks.
- At least one owner reviews ordinary changes. Security, persistence/migration, cryptography, backup/restore, accessibility, localization, and release-pipeline changes require the relevant specialist owner.
- The author cannot be the sole approver of a high-risk change.
- Squash merge is the default; the resulting commit follows the convention in Section 21.
- Force-push and direct push to `main` are prohibited. Signed commits/tags are required for releases where repository hosting supports enforcement.
- Feature flags are not used to keep incomplete user-facing features on `main` unless the disabled path adds no permission, dependency, data format, background behavior, or privacy surface.

### 20.3 Release and hotfix

- Releases are immutable annotated tags using `vMAJOR.MINOR.PATCH+BUILD` and are created from a reviewed `main` commit.
- A short release branch is allowed only during Play stabilization when store metadata or a critical fix must be isolated. It is deleted after release and every change returns to `main` immediately.
- Hotfixes branch from the production tag, pass the same relevant gates, ship, and merge back to `main` before other release work continues.
- `main` must never depend on an unreleased long-running branch for schema compatibility or user-data safety.

## 21. Commit Message Convention

Patram uses Conventional Commits for human-readable history, automated release notes, and change-risk classification.

### 21.1 Format

```text
type(scope): imperative summary

optional rationale and consequences

optional issue, migration, security, or breaking-change footer
```

Allowed types:

- `feat` — approved user-visible capability within current scope;
- `fix` — defect correction;
- `refactor` — internal change with no intended behavior change;
- `perf` — measured performance/resource improvement;
- `test` — test-only change;
- `docs` — documentation-only change;
- `build` — toolchain/dependency/build configuration;
- `ci` — pipeline change;
- `chore` — bounded maintenance;
- `security` — security hardening or vulnerability correction; and
- `revert` — explicit reversal.

Scopes use stable feature or capability names such as `digitization`, `library`, `vault`, `backup`, `routing`, `l10n`, `a11y`, or `android`.

### 21.2 Rules

- Summary is lowercase imperative, specific, and no longer than 72 characters where practical.
- The body explains why and user/data consequences when the change is not obvious.
- Breaking source or stored-format changes use `!` and a `BREAKING CHANGE:` footer with migration/rollback implications.
- Migration, permission, package, benchmark, and privacy changes name the relevant ADR or issue.
- Commit messages never contain user data, document samples, credentials, vulnerability exploit secrets, or recovery passphrases.
- “WIP,” “misc fixes,” “updates,” and generated default messages are not acceptable on `main`.

## 22. CI/CD Strategy

The CI/CD system is reproducible, least-privileged, and vendor-portable. Repository-owned tasks under `tool/` define the pipeline contract; a hosted CI service schedules those tasks. Flutter's official guidance supports automated build/test delivery and recommends validating the delivery workflow locally before moving it to hosted CI ([Flutter continuous-delivery guidance](https://docs.flutter.dev/deployment/cd)).

### 22.1 Pull-request pipeline

Every pull request runs:

1. toolchain and lockfile verification;
2. dependency resolution from approved registries with cache integrity checks;
3. `dart format` verification;
4. `flutter analyze` with architecture/import rules;
5. localization generation and English/Hindi completeness checks;
6. generated-file consistency checks where generation is used;
7. unit, provider, repository-contract, and widget tests;
8. Android host/native unit tests;
9. manifest merge inspection for permissions, exported components, backup rules, and SDK metadata;
10. dependency license, vulnerability, provenance, and forbidden-SDK audit;
11. debug/profile compilation as appropriate; and
12. a production-mode unsigned AAB build for buildability and size inspection on trusted internal PRs.

Fork/untrusted PRs receive no signing, Play, or secret credentials.

### 22.2 Main and scheduled pipelines

On `main`:

- repeat the PR gate from a clean environment;
- run Android emulator integration tests on representative API levels;
- produce reproducible benchmark/profile artifacts;
- run offline/no-network process tests;
- archive test reports, dependency inventory/SBOM, manifest, binary-size report, and artifact hashes.

Scheduled and release-candidate pipelines additionally run:

- locked OCR/search corpora and maximum-document tests;
- repository migration matrix from every released schema;
- backup adversarial and restore-equality tests;
- physical BD-1, BD-2, and BD-3 performance, memory, battery, thermal, camera, and system-surface tests;
- TalkBack, 200% text-scale, Hindi, and screenshot/recents privacy checks;
- static security analysis and secret scanning; and
- Play pre-launch/internal-track checks.

### 22.3 Build configurations

Patram defines only the configurations needed for engineering:

- **development:** local debugging and deterministic fake capability injection;
- **benchmark:** production-equivalent optimization and permissions with benchmark observability/test fixtures; never published;
- **production:** release optimization, no test hooks, no debug logging, no remote telemetry, and no forbidden permission.

No configuration represents a staging backend because no backend exists. Flutter tooling may require a narrowly isolated debug-only Internet permission for local VM-service operation; it must live only in the non-distributable debug source set, may not be used by product code, and is prohibited from benchmark, profile used for release evidence, production, and every Play-distributed merged manifest.

### 22.4 Signing and secrets

- Play App Signing holds the production signing key; CI uses a protected upload credential with least privilege.
- Signing and Play credentials live in the CI secret manager, are unavailable to PR jobs, are rotated, and are never printed or persisted in artifacts.
- Release jobs run only from protected tags/commits in an approved environment with auditable human authorization.
- Build provenance binds source, lockfile, Flutter SDK, Android toolchain, and artifact hash.

### 22.5 Delivery

1. Build once from the approved tag.
2. Promote the same verified AAB through internal, closed, and production tracks; never rebuild between tracks.
3. Require manual product, engineering, design, security, and QA approval before production submission.
4. Use staged production rollout with monitored Android vitals and support signals.
5. Halt rollout on crash, ANR, integrity, privacy, accessibility, or migration regression.
6. Roll forward with a corrected build; do not rely on downgrading a migrated local store.

Public production deployment is never fully automatic.

## 23. Testing Strategy

Testing follows risk and architecture boundaries, not only a unit-test percentage.

### 23.1 Test layers

| Layer | Primary purpose | Required coverage |
|---|---|---|
| Domain unit tests | Invariants, value objects, state transitions, normalization policy | Fast, exhaustive cases and boundary values |
| Application unit tests | Workflow order, cancellation, transaction intent, typed failures | Success, every expected failure, interruption, idempotency |
| Riverpod/provider tests | Controller state, lifetime, invalidation, duplicate-intent protection | Isolated ProviderContainers with overrides |
| Repository contract tests | Same semantics across fake and production implementations | Ordering, Unicode, transactionality, migration, failure mapping |
| Adapter integration tests | Database, files, OCR, scanner, crypto, PDF, system-provider boundaries | Real local dependencies with synthetic data |
| Widget tests | Layout, interaction, localization, semantics, view-state mapping | Every screen/state in English and Hindi |
| Navigation tests | Redirect priority, safe back, lock, invalid identifiers, process restoration | Entire route table and guards |
| End-to-end tests | Core user outcomes through Flutter and Android surfaces | PRD acceptance paths and recovery paths |
| Physical-device benchmarks | Performance, battery, memory, thermal, camera/OCR quality | Fixed PRD devices and corpora |
| Security/adversarial tests | Archive parser, storage integrity, permissions, logs, recents, malformed input | Wrong passphrase, tamper, truncation, size abuse, process death |

### 23.2 Test organization

- `test/` mirrors `lib/`.
- `integration_test/` names complete user outcomes rather than screens.
- `test_support/` contains deterministic fakes, object builders, clocks, random sources, capacity controls, and reusable repository contracts.
- Small synthetic fixtures may be committed. Real personal documents are prohibited.
- Locked corpus files are referenced by version and SHA-256 manifest; tests fail on an unexpected hash.
- Golden tests are used selectively for stable component/layout contracts, not as the primary accessibility or behavior test.

### 23.3 Testing rules

- Prefer behavior fakes to interaction-heavy mocks. Mock only a narrow boundary when call semantics are the behavior under test.
- Tests do not reach private fields or rely on implementation timing. Use injected clocks, schedulers, and cancellation controls.
- Flaky tests are defects. A quarantined test requires an owner, incident link, and removal deadline; release-critical tests cannot be quarantined.
- No test uses arbitrary sleeps for workflow completion.
- Each production bug adds the lowest-level regression test that would have caught it and, when user-visible, a higher-level test if the boundary failed.
- Platform plugin upgrades run their adapter contract suite on physical devices before merge.

### 23.4 Critical suites

The following require complete branch/outcome coverage even if overall coverage is already high:

- scan workflow transition guards;
- prevention of unreviewed OCR save/index/export;
- atomic save and startup recovery;
- title/index consistency;
- Trash, restore, purge, and Erase All;
- authentication and content shielding;
- encrypted archive key derivation, authentication, format parsing, validation, staging, and replacement;
- storage migration and collection revision;
- permission/manifest and Android automatic-backup exclusions; and
- diagnostic redaction.

### 23.5 Coverage guardrails

- Pure domain and application code target at least 90% line coverage.
- The overall non-generated Dart target is at least 80% line coverage.
- Critical suites above are judged by complete decision/outcome coverage, not the aggregate percentage.
- Generated code, platform boilerplate, and declarative theme/localization output are excluded only with documented rules.
- Coverage may not be increased with assertion-free tests or by testing framework implementation details.

### 23.6 Release verification

The release candidate must pass PRD acceptance criteria, architecture fitness tests, locked datasets, accessibility, Hindi, offline-first, permission, Play, size, crash/ANR, and data-integrity gates. A date cannot waive a failed security, privacy, accessibility, or user-work test.

## 24. Package Selection Policy

Packages are borrowed operational responsibility. Each one consumes security review, update effort, binary size, permissions, build stability, and replacement cost for the life of the application.

### 24.1 Architecture-mandated foundations

| Role | Approved foundation | Boundary |
|---|---|---|
| UI framework | Flutter SDK stable | Presentation and Android host |
| State/DI | `flutter_riverpod` 3.3.x train | Composition and presentation only |
| Routing | `go_router` 17.3.x train | App routing only |
| Localization | `flutter_localizations`, `gen_l10n`, compatible `intl` | App localization boundary |
| Testing | Flutter SDK `flutter_test` and `integration_test` | Test code only |

Exact versions live in the lockfile. This table approves roles and major/minor trains at architecture adoption, not floating upgrades.

### 24.2 Selection scorecard

Before adding any direct or transitive package, an ADR or dependency review records:

1. the present user/engineering problem and why existing code/SDK cannot solve it safely;
2. publisher identity, repository, maintenance history, release cadence, open critical issues, and bus factor;
3. OS/API and pinned Flutter/Dart compatibility;
4. license compatibility and notices obligation;
5. binary size by ABI, startup, memory, battery, and build-time impact;
6. permissions, exported Android components, network behavior, data access, native code, and runtime downloads;
7. security history, vulnerability process, cryptographic claims, and supply-chain provenance;
8. offline behavior and behavior without Google Play services;
9. accessibility, localization, lifecycle, process-death, and cancellation behavior where relevant;
10. testability, deterministic behavior, migration path, and replacement boundary; and
11. evidence from BD-1/BD-2/BD-3 or an explanation why device testing is irrelevant.

### 24.3 Preference order

1. Dart/Flutter/Android standard capability already in the pinned toolchain.
2. Flutter-team maintained package.
3. Mature, focused, actively maintained community package with clear ownership.
4. A small Patram-owned adapter over a stable Android API.
5. A fork only as a temporary, time-bounded security fix with an exit plan.

Popularity alone is not evidence of suitability.

### 24.4 Capability-package gates

Storage/SQLCipher, camera/scanner, image processing, OCR/models, cryptography, PDF, secure storage, and document-provider packages are not approved by category name alone. Each must pass a focused spike against:

- no forbidden permission or Patram-process network connection;
- first-use airplane-mode operation;
- Android 10–16 lifecycle and process recreation;
- 40 MB initial download and 300 MB peak-memory ceilings;
- 25-page timing, battery, and cancellation budgets;
- content-free diagnostics;
- maintained license/security posture; and
- a replaceable adapter boundary.

The chosen package and version are recorded in a module ADR before production use.

### 24.5 Prohibited dependencies

- HTTP/network clients, Firebase, remote configuration, analytics, ad, attribution, remote crash-reporting, or behavioral telemetry SDKs.
- A second state manager, router, dependency container, service locator, or persistence framework that duplicates an approved responsibility.
- Packages requiring broad storage/media access, all-files access, undeclared exported components, background polling, automatic upload, or runtime OCR model downloads.
- Experimental packages in security-, storage-, migration-, capture-, OCR-, export-, or backup-critical paths.
- Unmaintained packages with no credible replacement, unpinned Git dependencies, unpublished binaries, closed-source document processing, or incompatible licenses.
- Packages added only to avoid a small, obvious, well-tested Patram implementation.
- Generic architecture/framework packages that obscure feature boundaries or generate business logic.

## 25. Dependency Update Policy

### 25.1 Source of truth

- `pubspec.yaml` uses explicit compatible ranges and never `any`.
- `pubspec.lock` is committed and is the exact application dependency graph.
- Production dependencies come from approved package registries or reviewed first-party source. Git/path dependencies are prohibited in release builds unless a time-bounded security exception names an immutable commit and exit plan.
- `dependency_overrides` are prohibited on `main` except for a documented, expiring emergency fix.
- Native transitive dependencies and OCR model artifacts are inventoried alongside Dart packages.

### 25.2 Update cadence

- Automated tooling checks weekly and opens reviewable PRs; it never auto-merges production dependencies.
- Security advisories are reviewed continuously and patched on the severity schedule in Section 1.
- Patch updates may be grouped only when they affect low-risk, independent tools and the failure source remains diagnosable.
- Minor updates to foundational packages are isolated by responsibility.
- Major updates are always dedicated migrations with changelog review, ADR impact assessment, and rollback plan.
- At least once per quarter, the team reviews abandoned/stale dependencies, licenses, transitive changes, size, and replacement readiness even if no version changed.

### 25.3 Update gate

Every dependency update must:

1. review changelogs, migration guides, new transitive dependencies, publisher/provenance changes, and open regressions;
2. regenerate and diff the lockfile intentionally;
3. rerun static analysis, full relevant tests, l10n generation, and production AAB build;
4. diff merged manifests, exported components, native libraries, SDK requirements, licenses, SBOM, and binary size;
5. verify no new network, permission, logging, background, or runtime-download behavior;
6. run adapter contract tests and relevant Android device tests;
7. rerun security and performance gates for storage, OCR, scanner, crypto, PDF, backup, Riverpod, GoRouter, and Flutter updates; and
8. record rollback instructions and any stored-format consequence.

### 25.4 Removal and replacement

- Each launch-critical dependency has a named owner and replacement plan.
- An abandoned package is replaced before it becomes incompatible with the next required Flutter or Android release.
- Wrappers must remain thin enough that replacement does not require domain/application changes.
- When a package is removed, unused permissions, native binaries, ProGuard/R8 rules, assets, generated files, and transitive packages are also removed and verified in the final AAB.

### 25.5 Renovation budget

Maintenance capacity is reserved every release cycle for toolchain and dependency health. Deferring updates to ship product scope is not acceptable when the deferral creates known security, Play-policy, data-integrity, or future-upgrade risk.

## Flutter Architecture Fitness Gates

The Flutter architecture remains valid only while these statements are continuously enforceable:

1. Domain and application packages compile and test without Flutter bindings, Riverpod, GoRouter, plugins, database drivers, or Android types.
2. No feature presentation/data implementation is imported directly by a sibling feature.
3. Widgets cannot access concrete repositories, storage, OCR, camera, cryptography, or platform channels.
4. Riverpod provider disposal cannot lose captured pages or reviewed text because recoverable state is repository-backed.
5. The router has one shallow stack, reveals no content before authorization, and cannot bypass safe workflow exit.
6. Signed Play artifacts contain no forbidden permission, remote SDK, debug hook, test fixture, or unsupported platform asset.
7. Heavy work stays off the UI isolate and meets all PRD performance, battery, memory, and cancellation budgets on physical benchmark devices.
8. Every stored-format and dependency change has migration, interruption, security, and rollback evidence.
9. English and Hindi generation is complete, and core flows pass TalkBack and 200% text scale.
10. Logs and global error handlers cannot serialize document content, secrets, routes, provider values, or plugin payloads.
11. CI can build and verify the tagged source using the pinned toolchain and lockfile without relying on undocumented runner state.
12. Package replacement remains possible at an adapter boundary without rewriting Patram's domain or weakening the frozen product promise.

## Closing Engineering Standard

Patram's Flutter codebase should remain understandable under growth, safe under interruption, and replaceable at its volatile edges. Frameworks coordinate the product; they do not define its truth. Durable state belongs to the Vault, business rules belong inward, Android capabilities remain bounded, and every convenience must survive the same privacy and quality promises made to the user.

**The Flutter application is successful when its structure makes the responsible path the easiest path for every engineer who maintains Patram.**
