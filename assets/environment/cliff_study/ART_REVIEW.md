# Cliff study — 2 December 2026

## Tight-bend geometry repair — latest evidence

The source shore folds were fixed with curvature-limited inner offsets and
gradual longitudinal narrowing. Independent saved-grid checks changed from
19/15 inversions and 425/384 overlaps (left/right) to zero. The two outer soil
strips also pass. All 40 bank boulders now use raycasts onto actual soil.

Both portable GLBs were rebuilt, freshly imported, rendered and checked for
nonadjacent intersections at the stated tolerances; see `export/shores/summary.json`
and the per-side `intersection_verification.json`. Matched before images remain.
The dark wedges disappeared in these views. The left narrowing still has a sharp
outer shoulder. This fixes a geometry defect, not the overall landscape's art
acceptance. Studio import and runtime verification remain open.

Status: INCOMPLETE, not approved for production. Main-agent visual review of the
saved Review.png after Blender rendered successfully. The independent reviewer
reached its tool/model usage limit before reviewing this second scene; do not
claim an independent approval.

Completed source preparation: official CC0 Coastal Cliff 01, reduced from its
57,726-triangle source LOD3 to 14,141 triangles. UV retained, diffuse/normal/
roughness maps linked. Four uniform-scale bank instances replace the former
vertically stretched giant boulders. The provided Sakura is included for scale.
Its source objects must be linked and evaluated before reading their world
transforms; snapshots are then taken before clearing parents. This fixes a
broken initial import pose in this study, not a change to the live game tree.

Remaining visual problems:

- The gravel support still reads as a broad flat temporary plane.
- The river is a flat blue ribbon, without a modeled bed, wet transition,
  convincing depth or shoreline detail.
- Long cliff sections need broken, overlapping transitions into smaller banks.
- The close tree crown is sparse/angular and occupies too much of the lower
  right view; its position, scale and material must be compared to Studio.
- The distant landscape, vegetation, atmosphere and sky are missing.

Next: create actual bank profiles/support meshes around the scan sections,
add a visible gravel bed and shallow edge, compose the distant landscape, then
review the complete scene from the real lobby camera. Only afterwards consider
Studio import with textures and runtime performance verification.

This file is an art assessment, not an automated geometry/animation verifier.
Neither this scene nor its experimental transforms were installed in Studio.

## Current complete-boulder ridge and portable infill

The cropped wall skyline and its capstones have been removed from the current
scene. Fifteen complete boulder scans use uniform scales. Upper courses are
buried more deeply into their supports, and a separate closed Blender soil model
fills the spaces between them. The soil crest has several saddles, a darker scree
material and only restrained grass. This is authored mesh infill, not Roblox
Terrain. The overall landscape remains incomplete and is not approved as final.

The saved scene passes both geometry checkers. `RidgeGeometryQA.json` checks
evaluated world vertices, uniform transforms, 20 BVH links, the closed and
consistently wound soil mesh, and base-course contacts. It cannot prove artistic
quality or physical stability. `GeometryQA.json` still confirms river seams and
clearance. Current scene draw count: 538,444 triangles, not a runtime frame test.

The infill alone has also been UV-unwrapped and baked to a local GLB with colour
and tangent-normal maps. The actual GLB was decoded and then freshly imported in
Blender; `export/ridge_infill/verification.json`, `roundtrip.json` and its review
image record that limited portability check. No Studio import or upload occurred.

## River geometry and night pass — current main-agent review

The saved scene now has an 81-row gravel bed (2.47 stud deepest point below
water), shallow wet shelves and separate rising shore meshes. The water surface
extends into the bank so its rectangular outer boundary is buried beneath soil.
Gravel, sand and grass colours use irregular blended distance masks instead of
hard material bands. Forty existing bank boulders were seated into the new soil;
629 grass clumps share four authored blade meshes. Outer soil infill closes the
previous visible void under the shores. The night panorama is graded blue.

Both `Review.png` and `WaterReview.png` were rendered in Cycles and inspected.
`GeometryQA.json` passes on the saved `.blend`: exact bed/bank seams, water
overlap, no cliff/water BVH candidate intersections, finite coordinates, no
degenerate triangles in grass templates. Scene draw count is 551,883 triangles.
This is not a Roblox frame-time or memory test.

Still INCOMPLETE for production. The distant Mountainside scans retain too much
of their cut rectangular outline; nine separate capstones did not fully solve
the silhouette and some read as added hats. The close water section is too
regular, grass coverage remains sparse, and the tree crown needs denser natural
flower/leaf grouping. The complete scene has not received independent approval.
Do not treat the numeric pass as approval of those visual defects.

## Mountainside horizon pass — rejected for this role

Reviewed `Review.png` and `WaterReview.png` after the current mountainside placement.
The staged **Mountainside** source is a good textured, volumetric rock scan, but the
current two-instance use is **not approved as the distant horizon**:

- It reads as two repeated, upright rectangular blocks. Their near-vertical outer sides
  and cut-off top contours are more visible than the rock strata.
- The pair is too exposed against the sky and has too little depth offset/occlusion. It
  therefore reads as a fence with a gap rather than a mountain range or canyon rim.
- Uniform scaling preserves the scan (correct); do not solve this by stretching its Z
  axis. The defect is composition and silhouette, not source quality.

Keep this asset as a **canyon-wall or partially buried midground outcrop**: show only
an irregular upper fraction behind bank rocks, tree canopy, terrain rises and fog. A
future horizon should be a composed silhouette with three or more depth-staggered
rock/hill masses of visibly different heights, yaw and burial depths. Its skyline must
step and taper across the frame rather than ending in two parallel vertical slabs.

`WaterReview.png` is useful evidence that the new water/shore geometry is readable,
but it is not an approval of the final night grade. The current frame remains too
bright and day-neutral for the requested moonlit lobby; retain the planned reflection,
exposure and atmosphere pass before judging its final material response.

No staged cliff or water asset from this review has been imported into Studio or
accepted for production.

## Latest ridge/infill pass — cave fixed, horizon still incomplete

Reviewed the new `Review.png` after the 15-boulder ridge, constrained tilt, deeper
burial and closed `RidgeSoilInfill` pass.

**What improved:** the prior dolmen/cave openings are gone. The visible boulders now
have believable buried contact and the QA-reported closed infill avoids exposing a
black void behind the upper row. This is a successful geometry-contact correction.

**What still fails visually:** the correction over-buried the ridge. From the lobby
camera it now reads mostly as a long, smooth green soil berm with a few disconnected
rocks laid on its top. The crest has a near-horizontal left section and does not
provide the requested distant rocky-hill silhouette. The result is no longer a cave,
but it is not yet a convincing continuous rocky ridge either.

Minimal next art pass, without Terrain or stretched scans:

1. Keep the closed infill, but sculpt its **visible crest** to follow the supporting
   rocks: make 3–4 broad, irregular saddles (not a constant green ramp) and bury its
   side edges below adjacent rock contact.
2. Expose only the upper 15–30% of several already-supported layer-1/layer-2 boulders
   at staggered depths. Their silhouettes should overlap the infill, while their lower
   bodies remain buried; do not raise a single boulder to bridge the whole span.
3. Give the fill a dark gravel/rock/soil response in the distant band. The current
   saturated green makes it read as a lawn/temporary cap, separating it from the
   scanned stones.
4. Preserve the tree-side occlusion and keep the final skyline lower than the sakura
   crown. The next review should show a broken, stepped ridge from left to centre,
   with no arch voids and no continuous horizontal green edge.

This is not a whole-scene approval. Water, tree foliage, foreground soil and the
night grade continue to require separate review.
