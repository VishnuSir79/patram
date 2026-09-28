# Patram Play Store Submission

Status: **Engineering complete; external production configuration pending**

This document records the Play Console values, upload-signing procedure, and
remaining release-owner actions for Patram 1.0.0. It does not contain signing
secrets.

## Release identity

| Item | Value |
|---|---|
| Application ID | `in.patram.app` |
| Version name | `1.0.0` |
| Version code | `1` |
| Minimum Android version | Android 10 / API 29 |
| Target and compile API | Android 16 / API 36 |
| Artifact | Android App Bundle |
| Recommended Play category | Productivity |
| Ads | No |
| Account or restricted access | No |
| Target audience | 13–15, 16–17, 18+ |
| Children under 13 | Not targeted |

API 36 satisfies Google Play's announced requirement for new mobile apps and
updates from 31 August 2026. Every production submission must recheck the
[current Target API policy](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL).

## Release notes

### English

Patram 1.0 introduces private, on-device document scanning with page review,
English and Hindi text recognition, editable OCR, local library search, Smart
ID layouts, and image or searchable PDF export. Documents remain on the device
unless you explicitly share or print an exported PDF.

### Hindi

Patram 1.0 में डिवाइस पर दस्तावेज़ स्कैनिंग, पृष्ठ समीक्षा, अंग्रेज़ी और
हिन्दी पाठ पहचान, संपादन योग्य OCR, स्थानीय लाइब्रेरी खोज, Smart ID लेआउट और
इमेज या खोज योग्य PDF निर्यात शामिल हैं। दस्तावेज़ आपके स्पष्ट रूप से साझा
या प्रिंट करने तक डिवाइस पर रहते हैं।

Use these notes only with the signed, verifier-configured candidate that passes
the Play license-test and physical-device qualification matrices.

## Data Safety draft

This is a technical draft, not a substitute for the Play Console declaration
or legal review.

| Play question | Draft answer | Evidence or condition |
|---|---|---|
| Does the developer collect user data? | Yes, limited billing and SDK diagnostics data | Product ID and purchase token are transmitted to Patram's verification service solely to validate Premium status. ML Kit may collect device/app information, per-installation identifiers, performance and API metrics, feature input/output sizes, event types, and error codes for diagnostics and usage analytics. Document images and recognized text remain local. |
| Does the developer share user data? | No | PDF share and print are explicit user-initiated system handoffs. |
| Data processed ephemerally | Document images and recognized text | Processing occurs on-device. |
| ML Kit diagnostics | Collected for analytics and diagnostics | Google states the SDK encrypts this data in transit and does not transfer it to third parties. Document images and recognized output are not sent to Google. |
| Camera access | Required only when the user starts scanning | Runtime `CAMERA` permission. |
| Photos and videos permission | Not requested | Gallery selection uses the system picker boundary. |
| Biometric data | Not accessed or stored | Android returns only authentication success or failure. |
| Account deletion | Not applicable | Patram has no account. |
| Local deletion | User-controlled | Deleted documents move to Trash and can be restored or permanently deleted. Erase All Data removes all Patram-owned local data. |
| Encryption at rest | Yes | Document images, OCR text, Smart ID data, and metadata use authenticated encryption backed by Android Keystore-protected key material. |
| Encryption in transit | Yes | The verification client accepts only an HTTPS endpoint; document content is never transmitted. |

Before submission:

- verify every direct and transitive SDK against its current Data Safety
  guidance;
- repeat a release network audit in airplane mode and with a monitored device;
- ensure the Play declaration matches PDF share, print, photo picker, and
  device-authentication boundaries;
- declare purchase-token and subscription-status verification accurately,
  including retention and deletion behavior at the verification service;
- confirm the encrypted-storage implementation with the final release build
  and retain the independent security-review evidence.

Google requires every published app, including an app that collects no user
data, to complete the
[Data Safety form](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en)
and provide a privacy policy.

## Privacy policy checklist

The in-app policy is informative but is not sufficient for Play submission.

- [ ] Publish a public, non-geofenced HTML privacy-policy URL.
- [ ] Name Patram and the legal developer entity shown on the store listing.
- [ ] Provide a privacy contact address or inquiry mechanism.
- [ ] Describe camera, local files, OCR text, titles, searches, authentication,
      share, print, retention, deletion, and uninstall behavior.
- [ ] Identify every third-party SDK and its actual data behavior.
- [ ] Explain that user-initiated exports leave Patram's protection.
- [ ] State the retention and deletion policy precisely.
- [ ] Describe Patram's encrypted-at-rest storage and user-controlled encrypted
      backup accurately, after the release security review confirms the final
      shipping configuration.
- [ ] Add the same policy URL to Play Console and expose it inside Patram.
- [ ] Complete legal review for the declared teenage audience and launch
      regions.

The configured `https://patram.app/privacy` destination must be verified before
submission. At the time of this audit, the domain serves a separate Patram file
sharing product and no public mobile-app privacy policy could be verified at
that path.

The current Google Play policy requires an in-app policy and a Play Console
link, developer identity/contact information, data handling, security, and
retention/deletion disclosures:
[Developer Program Policy](https://support.google.com/googleplay/android-developer/answer/17105854?hl=en).

## Upload-key signing

The Gradle release configuration accepts either `android/key.properties` or
four environment variables. A partial or absent configuration fails release
builds so an unsigned artifact cannot be mistaken for a submission candidate.

### Remaining owner-controlled steps

1. Create the Patram upload key outside this repository using Android Studio's
   **Generate Signed Bundle or APK** flow or the following equivalent command.
   Do not run this command in CI and do not commit its output:

   ```text
   keytool -genkeypair -v -keystore C:/secure/patram-upload.jks -alias patram-upload -keyalg RSA -keysize 4096 -validity 10000
   ```

2. Back up the keystore and credentials in two separately controlled secure
   locations. Restrict access to release owners.

3. Configure one of these methods:

   - copy `android/key.properties.example` to the ignored
     `android/key.properties` file and replace every placeholder; or
   - set `PATRAM_UPLOAD_STORE_FILE`, `PATRAM_UPLOAD_STORE_PASSWORD`,
     `PATRAM_UPLOAD_KEY_ALIAS`, and `PATRAM_UPLOAD_KEY_PASSWORD` in the
     protected CI secret store.

4. Build the signed bundle:

   ```text
   flutter clean
   flutter pub get
   flutter analyze
   flutter test
   flutter build appbundle --release
   ```

5. Verify the signature before upload:

   ```text
   jarsigner -verify -verbose -certs build/app/outputs/bundle/release/app-release.aab
   ```

6. Export the upload certificate when Play Console requests it:

   ```text
   keytool -export -rfc -keystore C:/secure/patram-upload.jks -alias patram-upload -file C:/secure/patram-upload-certificate.pem
   ```

7. Enrol in Play App Signing and upload only the signed AAB. Google documents
   the separation between the upload key and app-signing key in
   [Sign your app](https://developer.android.com/studio/publish/app-signing).

8. Enable two-step verification for every Play Console release owner and
   document key-loss and upload-key reset ownership.

## Play Console completion checklist

- [x] Replace the default Flutter launcher icon with approved Patram artwork,
      including adaptive, round, monochrome, and splash assets.
- [ ] Prepare phone screenshots from the reviewed release build.
- [ ] Provide short and full store descriptions in English and Hindi.
- [ ] Select **Productivity** and only directly relevant tags.
- [ ] Declare target ages 13–15, 16–17, and 18+.
- [ ] Declare that the app contains no ads.
- [ ] Complete the IARC content-rating questionnaire.
- [ ] Complete Data Safety.
- [ ] Add the reviewed public privacy-policy URL and support contact.
- [ ] Complete developer identity and package-name verification.
- [ ] Confirm whether the developer account must complete Google's closed-test
      production-access requirement.
- [ ] Upload a signed AAB to internal testing, then run Play pre-review checks.
- [ ] Review Play-generated download size and device compatibility.
- [ ] Promote only after every launch blocker in the readiness report is closed.
