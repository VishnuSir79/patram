# Geometry Audit Sprint 1 — Implementation Report

## Scope

This sprint changes native document geometry only. OCR and all enhancement
filters remain outside the change boundary.

## Root cause

The detector treated text-bearing edge components as document proposals. Its
2.5% area gate admitted text blocks and UI rectangles, its score rewarded text
density, and export refined the selected polygon a second time. Consequently,
the debug mask described ink fragments, the winner could be an inner text
region, and the perspective polygon could differ from the overlay.

## Before and after

| Stage | Before | After |
| --- | --- | --- |
| Document mask | Fragmented bright/low-texture pixels with text-sized components | Union of illumination-normalized paper-likelihood masks, reconstructed and reduced to page-sized convex components |
| Component gate | Components and contours from 2.5% of the frame | Components and contours must cover at least 35% of the frame |
| Border handling | Candidates could survive with one or two frame contacts | Any candidate touching the exclusion band is removed before assessment |
| Candidate sources | Fused text edges, connected components, paper masks, and Hough proposals | Cleaned paper boundary, cleaned paper mask, and page-scale Hough proposals only |
| Candidate count | Up to 144 proposals and 24 diagnostic overlays | At most five deduplicated page proposals and five diagnostic overlays |
| Winner score | Included text density and background heuristics | Area, rectangularity, convexity, aspect ratio, and four-corner confidence only |
| Perspective | Full-resolution refinement and boundary expansion could rewrite the winner | The normalized winning polygon is scaled once and passed directly to the single perspective warp |
| Overlay | Detector winner before later export refinement | The exact normalized geometry consumed by perspective |

The real-device bundle files used to identify the failure were not present in
the workspace, and no Android device was connected during validation. No
synthetic image has been presented as an after screenshot. A new real-device
bundle must be exported from the generated debug APK to complete the visual
before/after comparison.

## Mathematical selection model

A connected mask component is retained only when:

`componentArea / imageArea >= 0.35`

and its bounding box does not intersect the exclusion band:

`max(3 px, 0.006 * min(imageWidth, imageHeight))`.

For each valid quadrilateral, the normalized winner score is:

`S = 0.24*sqrt(areaRatio) + 0.23*rectangularity + 0.16*convexity + 0.13*aspect + 0.24*cornerConfidence`

where:

- `rectangularity = quadrilateralArea / minimumAreaRectangleArea`;
- `cornerConfidence = 0.65*rightAngleQuality + 0.35*minimumCornerEdgeSupport`;
- aspect score measures proximity to supported document proportions;
- all terms are bounded to `[0, 1]`.

Area therefore establishes page scale without becoming a largest-contour
selector. A large table boundary touching the frame is rejected before scoring,
while small text and UI rectangles fail the 35% gate.

## Files changed

- `android/app/src/main/kotlin/in/patram/app/ProductionDocumentGeometryDetector.kt`
- `android/app/src/main/kotlin/in/patram/app/DocumentVisionProcessor.kt`
- `docs/validation/GEOMETRY_AUDIT_SPRINT_1_ROOT_CAUSE.md`
- `docs/validation/GEOMETRY_AUDIT_SPRINT_1_REPORT.md`

## Focused validation

- Native Kotlin and Android debug compilation: passed through
  `flutter build apk --debug`.
- Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`.
- APK size: 338,598,951 bytes (322.91 MiB).
- APK SHA-256:
  `336F91B34FC6FDE7820922AAB10E6373DFBC14750A405981713C5F77D122B84D`.
- Connected Android devices: none.
- Real-device debug bundle regeneration: pending device execution.

## Physical acceptance checklist

Export one bundle from the new APK and verify:

- `document_mask.png` contains one solid white page component;
- `candidate_contours.png` contains no more than five page-scale candidates;
- `winning_polygon.png` marks the four outer paper corners;
- `overlay.jpg` matches the same four points;
- `perspective.jpg` contains the complete page without clipping.
