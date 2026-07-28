# GitHub Backup Report

**Project:** Patram (पत्रम्)

**Report date:** 28 July 2026

**Repository branch:** `main`

## Repository Status

Git was already initialized when this backup task began. The existing
repository and its history were preserved; `git init` was not run again.

| Item | Result |
|---|---|
| Git repository | Verified |
| Existing initial commit | `bbaef3c` — `feat: initial Patram foundation and scanner architecture` |
| Engineering-complete snapshot | `915c8ceb801822afa3ed1863afc962c5c8ee5485` |
| Snapshot message | `Patram v1.0 Engineering Complete` |
| Current branch | `main` |
| Release tag | `v1.0.0-rc1` |
| Working tree | Clean after the report commit and tag |
| Existing remote | `origin` → `https://github.com/VishnuSir79/patram.git` |
| Remote mutation during this task | None |
| GitHub repository creation | Not performed |
| GitHub push during this task | Not performed |

The release tag identifies the final local release-candidate state, including
this report. The engineering snapshot hash above identifies the application
and release-documentation backup audited before this report was added.

## Files Tracked

The engineering snapshot tracks 360 files. The final tagged state tracks 361
files after adding this report.

Tracked project areas include:

- Flutter application sources under `lib/`;
- automated tests under `test/`;
- Android project sources and resources under `android/app/src/`;
- approved Android build and release configuration;
- brand and font assets under `assets/`;
- product, architecture, design, release, and qualification documentation;
- the purchase-verification service source, lockfile, tests, and deployment
  instructions under `backend/purchase_verification/`;
- `pubspec.yaml` and `pubspec.lock`; and
- root Flutter project metadata required to reproduce the project.

`ios/` is not ignored, but no iOS directory exists in the current project
snapshot.

## Files Ignored

The repository excludes generated output, local tooling state, caches,
credentials, and signing material. Relevant rules include:

```text
build/
.dart_tool/
.packages
.flutter-plugins
.flutter-plugins-dependencies
.idea/
.vscode/
.gradle/
android/.gradle/
local.properties
*.iml
```

Additional security and release exclusions include:

```text
key.properties
*.jks
*.keystore
*.p12
*.pfx
*.key
*.pem
.env
.env.*
google-services.json
service-account*.json
backend/purchase_verification/node_modules/
```

The ignore audit confirms that `lib/`, `assets/`, `docs/`,
`android/app/src/`, `ios/`, `pubspec.yaml`, and `pubspec.lock` are not ignored.
Release documentation is tracked.

## Safety Audit

| Verification | Result |
|---|---|
| Generated Flutter output tracked | None |
| Generated Gradle output tracked | None |
| IDE metadata tracked | None |
| `android/local.properties` tracked | No |
| Keystore or signing key tracked | None |
| Environment file tracked | None |
| Service-account credential tracked | None |
| Google services credential tracked | None |
| PEM private key tracked | None |
| High-confidence API/token pattern found | None |
| Embedded password or private-key assignment found | None |

`android/key.properties.example` is intentionally tracked because it contains
only documented placeholders:

```text
storeFile=C:/secure/patram-upload.jks
storePassword=replace-with-secret
keyAlias=patram-upload
keyPassword=replace-with-secret
```

No real signing value is present in that file.

## GitHub Commands

The following is the exact reference sequence for initializing and publishing
a fresh local Patram repository. Replace `<USERNAME>` before use:

```bash
git init
git add .
git commit -m "Patram v1.0 Engineering Complete"
git branch -M main
git remote add origin https://github.com/<USERNAME>/Patram.git
git push -u origin main
git tag -a v1.0.0-rc1 -m "Patram v1.0.0 Release Candidate 1"
git push origin v1.0.0-rc1
```

For this existing repository, do not run `git remote add origin` because
`origin` already exists. If the owner intentionally wants to replace the
current remote URL, use:

```bash
git remote set-url origin https://github.com/<USERNAME>/Patram.git
git push -u origin main
git push origin v1.0.0-rc1
```

## Backup Verification

- The repository is initialized and readable.
- The existing history was preserved.
- The engineering-complete snapshot commit exists.
- The branch is `main`.
- Exactly one release tag, `v1.0.0-rc1`, is present.
- The final working tree is clean.
- Generated files and local caches are not committed.
- No detected secret, keystore, private key, local configuration, or API key is
  committed.
- No remote repository was created automatically.
- No network push was performed. The GitHub backup becomes remote only after
  the repository owner runs the documented push commands.
