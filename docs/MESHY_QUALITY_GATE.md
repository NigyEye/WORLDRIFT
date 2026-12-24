# Meshy quality gate: layered R15 armor

## Scope and current workflow

The current `tools/art/meshy_ash_equipment.py` workflow submits **single isolated equipment pieces** (bow, bracer, boot) as text-to-3D preview tasks, then separately refines with PBR and downloads all returned assets. It persists task IDs in `assets/meshy/ash_equipment/<part>/tasks.json`. It has no prompt lint, geometry inspection, R15 fitting test, or automatic acceptance step. A paid refine can be triggered by the `refine` stage.

This document defines a review protocol for a future **layered R15 armor set**. It does not request or authorize asset generation. Before running `submit` or `refine`, record the prompt-review decision and ensure the generation is within the user-authorized task and spending constraints. The reviewer can be the designated sub-agent; this protocol does not add a new user-approval requirement.

The hero roster in `src/shared/HeroData.luau` includes the Iron Warden (tank), Ash Hunter (physical ranged carry), and Mahoraga (adaptive fighter), among others. The design document calls for distinctive silhouettes and coherent equipment, with original expression rather than directly copying another franchise. These roles can guide visual briefs, but hero gameplay values do not determine armor geometry.

## Choose the Roblox attachment method before writing the prompt

Every brief must say which deliverable is intended; do not mix them in one generation:

- **Rigid armor accessory:** a separate accessory/mesh attached to a named R15 body location using compatible attachment points. Best for a small set of rigid plates, bracers, pauldrons, or belt pieces. Preserve shoulder, elbow, wrist, hip, knee, and ankle movement clearance.
- **Layered clothing:** a clothing asset intended for Roblox’s layered-clothing pipeline, with the required cage/wrap workflow completed outside Meshy. A textured sculpt alone is not a valid layered-clothing deliverable.
- **Modular armor set:** multiple independently inspectable rigid pieces (for example chest, left/right shoulder, forearm, belt, thigh, shin). Each piece needs a clear attachment location and must remain separate in the source/export where practical.

If the intended deliverable or body scale is unspecified, stop at prompt review and resolve it before generation. Do not describe “R15 compatible” as proof of actual fit.

## Preflight prompt review (designated reviewer)

Before any preview submission, a reviewer checks and records:

1. **Character and originality:** the hero name, role, silhouette, and original motifs are stated. Avoid named franchise characters, logos, signature costume layouts, and distinctive copied symbols. “Inspired by” is not a substitute for an original design brief.
2. **Deliverable and count:** identify the attachment method, body scale/reference, each included piece, and whether left/right pieces are mirrored or intentionally asymmetric. State that the pieces are separate and individually removable; do not ask for one fused full-body shell.
3. **Joint clearance:** explicitly leave free articulation at neck, shoulders, elbows, wrists, waist, hips, knees, and ankles. Specify that plates stop short of joint pivots, do not bridge moving limbs, do not cover hands/feet, and do not intersect the head or torso. Allow clearance for the target R15 proportions and animation poses.
4. **Construction:** ask for coherent thickness, closed surfaces where appropriate, clean bevels, readable plate overlap, no floating fragments, no hidden internal shells, and no paper-thin spikes or accidental holes. Distinguish decorative trim from structural plates.
5. **Texture/PBR:** state a restrained material palette and realistic surface response: base color/albedo consistent with the reference, roughness variation, metallic only on actual metal, and normal detail at a scale appropriate for Roblox. Do not bake strong lighting, shadows, glow, or AO into albedo. Emissive accents must be sparse and separately identifiable if supported.
6. **Output constraints:** neutral presentation, full object visible, no mannequin/body/base/scenery/text/watermark unless explicitly needed for the chosen pipeline. Request useful front/side/back views for a modular set. Avoid requesting unsupported polygon counts or topology guarantees as if Meshy can ensure them.
7. **Reviewability:** save exact prompt text, intended target, reference images and their rights/source, Meshy mode, and reviewer decision. Prompt must not contain contradictory instructions such as “single piece” and “separate plates.”

### Prompt checklist template

```text
Original [hero/role] armor for the CombatCore project; do not reproduce a named
existing character, logo, or franchise costume. Deliverable: [rigid accessory /
layered-clothing source / modular rigid set] for [specified R15 scale/reference].
Include only these separate, removable pieces: [enumerate]. Keep shoulder,
elbow, wrist, waist, hip, knee, and ankle articulation clear; no plate bridges a
joint or intersects the body in neutral pose or common combat poses. Use [palette]
with physically plausible [metal/leather/cloth] roughness and restrained normal
detail; keep lighting and shadows out of base color. Clean, readable thickness,
overlap, and silhouette; no holes, stray fragments, paper-thin geometry, fused
limbs, text, logos, mannequin, or scenery. Show complete pieces in neutral
front/side/back views. This is a visual mesh draft and must be manually fitted,
retopologized/wrapped as needed, and validated in Roblox Studio before use.
```

This template is a starting point only. The reviewer must tailor it to a specific hero and attachment strategy, not submit the template verbatim.

## Post-generation acceptance (manual, non-automatic)

The following are **human review criteria, not an automatic acceptance system**. Passing a Meshy task status or receiving PBR maps is not acceptance. A reviewer should inspect the downloaded source and test in Blender and Roblox Studio before any production integration.

### Geometry and fit

- Verify the expected number of distinct pieces and that they can be separated/hidden independently. Reject accidental fused armor, body geometry, or stray decorative fragments.
- Inspect front, side, back, top, and close views. Reject holes, non-manifold/open edges where a closed shell is required, self-intersections, inverted faces, severe thin slivers, detached islands, and obvious mesh damage. Check normals and apply transforms before export.
- Check scale, pivot, orientation, thickness, and attachment location against the intended R15 reference. Fit each item to its intended body area; do not rely on prompt text or bounding boxes alone.
- Test neutral pose and representative R15 animation poses. Reject clipping into torso/limbs, gaps that expose unintended intersections, blocked shoulder/elbow/wrist/hip/knee/ankle motion, and armor that floats or shifts away from attachments.
- For layered clothing, confirm the proper Roblox cage/wrap process and test the actual layered asset on the target avatar. A Meshy mesh without that step is not accepted as layered clothing.
- Confirm visible silhouettes and scale from gameplay camera distance. Remove or simplify details that collapse into noise at Roblox viewing distance.

### PBR and visual quality

- Open every delivered map and confirm correct assignment, dimensions, color-space handling, and UV coverage. Look for seams, stretched texels, mirrored text/symbols, overlap errors between separate parts, and empty or corrupted regions.
- Base color should communicate the chosen material without baked shadows or highlights. Metallic should be limited to metal; roughness should distinguish metal, leather, and cloth. Normal maps must add controlled surface detail without dents, noisy speckling, or lighting-like artifacts.
- Check edge wear, rivets, seams, and emissive details at both close and gameplay distances. Reject excessive gloss, uniformly metallic materials, muddy dark albedo that disappears under night lighting, high-frequency noise, and unsupported “glow” that only exists as painted color.
- Test under the project’s night lighting and a neutral Studio light. Keep team/hero readability and avoid relying on one lighting setup to hide defects.

### Final decision record

Record one of `ACCEPT FOR ROBLOX FITTING`, `REVISE`, or `REJECT`, with reviewer, date, task ID, prompt version, target attachment method, screenshots, and concrete defects. `ACCEPT FOR ROBLOX FITTING` only means the draft may proceed to manual fitting/import work; it does not mean production-ready or automatically approved. Production integration requires a separate Studio fit check and project-owner review.

## Safe use of the existing CLI

The current script is a task runner, not a quality gate. Its `submit` path calls Meshy preview generation; `refine` calls PBR refinement; `download` retrieves refined assets. Keep those operations outside prompt review. A future operator should inspect the exact CLI usage and credit cost immediately before any authorized operation, preserve the task record, and stop on ambiguous status rather than creating duplicate tasks. Never treat this checklist as a command to generate or refine an asset.
