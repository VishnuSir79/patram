# Geometry Audit Sprint 1 — Root Cause

## Evidence

The real-device Scanner Debug Bundle shows a fragmented `document_mask.png`,
text/UI-sized regions in `candidate_contours.png`, a text-region winner in
`winning_polygon.png`, and the same incorrect region entering perspective
correction.

## Stage findings

- **Edge detection:** The edge map contains useful page-border evidence, but it
  also contains dense internal text and UI edges. The failure begins when those
  internal edges are allowed to generate document candidates.
- **Document mask:** Failed. The current mask retains local bright/low-texture
  pixels and does not reconstruct a solid paper component after text creates
  holes. It therefore describes fragments rather than the complete sheet.
- **Paper/desk separation:** The observed primary failure is fragmentation, not
  a confirmed paper/desk merge. The mask does not provide a coherent paper
  region from which this distinction can be scored reliably.
- **Contour filtering:** Failed. The current minimum candidate area is 2.5% of
  the image, and proposals are also generated from fused-edge connected
  components. Text blocks and UI rectangles therefore qualify as documents.
- **Polygon scoring:** Failed. Candidate score includes text-density evidence
  and has no explicit page-area or rotated-rectangle fit term. A text-rich inner
  rectangle can outrank the outer paper boundary.
- **Perspective refinement:** The initial wrong winner is the primary cause.
  Full-resolution detection and export then refine and expand the polygon again,
  allowing the crop geometry to diverge from the winning-polygon overlay.

## Corrective boundary

Sprint 1 will change only native document geometry. It will build a solid
paper-likelihood component, reject candidates below 35% of frame area or
touching the image boundary, limit candidate sources to page-scale evidence,
score page candidates by area and quadrilateral quality, and pass the same
winning polygon unchanged to both overlay and perspective warp.
