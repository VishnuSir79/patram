# Phase 2A — manual camera capture and gallery intake

## Implemented flow

Home → Scanner → capture JPEG → common photo review → Retake / Use Photo →
confirmation. Home Import and the scanner gallery shortcut enter that same review.
Accepted pages are accessible using the existing Recent Documents rows. Home's
branding, layout and package name are unchanged.

CameraX 1.6.2 binds Preview and ImageCapture to the navigation entry's lifecycle.
Only its own use cases are unbound when the viewfinder leaves composition. CameraX
owns background workers; callbacks use the shared coroutines IO executor. There
are no application-owned camera threads or continuous analysis frames.

The rear camera is selected explicitly. ImageCapture prefers the highest available
4:3 resolution, maximizes capture quality and writes 95-quality JPEG. No capture
viewport crop, downsampling, filtering or recompression is applied to originals.
PreviewView FIT_CENTER preserves aspect ratio. A static guide is purely visual.
OrientationEventListener updates capture rotation, including 180° changes and
rotations while display rotation is locked. EXIF rotations/reflections are applied
to sampled previews only.

## Ownership and recovery

- UUID filenames live under private `filesDir/originals/`. In-progress writes are
  in its `.pending` subdirectory, never in cache or shared media storage.
- Camera/gallery files are validated with dimensions and a sampled decode. Gallery
  input streams to disk with a 150 MB ceiling and cancellation checks; unsupported
  or damaged formats show an error. Temporary URI permission is sufficient for the
  immediate copy. No broad media/storage permission or retained external URI is used.
- `ScanPage` includes pageId, originalImagePath, createdAt, CAMERA/GALLERY source,
  pixel dimensions and EXIF orientation. Future crop/rotation/filter parameters
  should produce separate derived files instead of overwriting originals.
- Use Photo atomically marks a small JSON page record accepted before displaying
  success. Accepted records reload after restart; no Room database is built.
- Back from review asks before discard. Retake only removes the unaccepted draft;
  imported originals in the external gallery are never modified or deleted.
- Back and repeated shutter/accept actions are disabled while writes are active.
  Camera callbacks after cancellation may delete only their own staging file.
  SavedStateHandle restores completed review/acceptance. An unfinished copy/capture
  interrupted by process death is cleaned on flow restoration and explained to the
  user. Already accepted originals are retained.
- Unaccepted orphan drafts from force-stop/task removal are not automatically swept;
  no broad cleanup risks deleting accepted photos. Full draft management belongs
  with the document-storage phase.

## Real-phone verification (owner)

1. Fresh permission: Scan → Allow → rear preview. Capture a readable page; verify
   fitted upright preview, Retake, then Use Photo and confirmation.
2. Deny once, then retry. Deny permanently, open Settings, allow Camera and return.
   Ensure no dialog loop; Gallery remains available throughout.
3. Test flash Off/On/Auto on supported hardware; no-flash devices disable it.
4. Rotate portrait/landscape/reverse portrait before capture, with screen rotation
   locked/unlocked. Confirm the preview is neither stretched nor mirrored.
5. Import JPEGs with EXIF rotation/mirroring, PNG and a large phone photo. Cancel
   the picker from Home and scanner. Try an unreadable/unsupported image.
6. Review → Back → keep reviewing/discard. Use Choose another for gallery imports.
   Check the external gallery original remains unchanged.
7. Use Photo → Done → Recent Documents → open photo. Restart Patram and reopen it.
   Search the accepted page's displayed date.
8. Background, rotate or interrupt capture/import. Verify a complete review or an
   understandable interruption error. Rapidly tap shutter to check duplicate guards.
9. Check low-storage/write failures and camera-in-use/no-rear-camera cases where
   available. Prior accepted pages must remain intact.
10. Check dark/light Home, scanner system bars, large text, TalkBack, gesture and
    three-button navigation, landscape and display cutouts.

No emulator, installation or device automation is part of this implementation.
One final normal debug build is planned; retry only for genuine build errors.

## Deferred

No OpenCV, edge detection, auto capture, crop handles, perspective correction,
filters, OCR, PDF, subscriptions, Smart ID or cloud sync. Each acceptance is a
single photo/page, not a fully modeled multi-page document.

References: [CameraX releases](https://developer.android.com/jetpack/androidx/releases/camera),
[capture](https://developer.android.com/media/camera/camerax/take-photo),
[rotation](https://developer.android.com/media/camera/camerax/orientation-rotation),
[Photo Picker](https://developer.android.com/training/data-storage/shared/photo-picker).
