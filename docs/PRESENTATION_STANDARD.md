# Presentation Standard

> **Template:** replace `<...>` placeholders with your game's camera bands,
> palette, and readability targets. The process and review rules below apply to
> every game by default.

This document defines the visual bar every scene, model, effect, and UI element
is judged against. `docs/GAME_BIBLE.md` records the concrete numbers, assets,
and design decisions that meet this standard.

## Judge at Gameplay Distance First

Always evaluate every model, environment, effect, and UI element from the
**default gameplay camera first**. Close-up fidelity is valuable, but if an
object looks detailed up close and reads as mud or noise at gameplay distance,
it fails.

| Camera band | Distance / framing | What must read clearly |
|---|---|---|
| Default gameplay | `<e.g. 12 m follow / 40 m tactical>` | `<Silhouettes, player/target readability, hazards, core HUD>` |
| Close-up / inspect | `<e.g. 3–6 m>` | `<Surface materials, bevels, proportions, animations, contact shadows>` |

## What the Player Must Always Read

Define the 4–6 signals the player cannot lose track of during play:

- **Identity & role:** `<how distinct entities/interactables read by silhouette>`
- **State & feedback:** `<health, charge, speed, selection, or progress>`
- **Intent & action:** `<telegraphs, trajectories, orders, or motion cues>`
- **World grounding:** `<lighting, shadows, and contrast against the ground>`

## Free Commercial Assets Only

Every 3D model, texture, sky, font, music track, and sound effect in the public
repo must have a clear free commercial licence (**CC0** or **CC BY**), pass
provenance checks (`tools/blender/gltf_provenance_scan.py`), and be logged in
`assets/CREDITS.md` (with licence texts in `assets/licenses/`) and
`assets/models/manifest.json`.

Where free assets leave a visual gap, record the gap honestly in
`docs/GAME_BIBLE.md` and either improve it with original/kitbashed CC geometry
(`tools/blender/mesh_kit_lib.py`) or stay within free options — never pull in
paid packs, unclear licences, or commercial-game rips.

## Lighting, Materials & UI Baseline

- **Consistent scale and grounding:** `1 unit = 1 meter`, ground origin
  (`min_y = 0`), soft grounding shadows, and calibrated proportions checked
  against real-world references.
- **Readable UI contrast:** HUD and menus stay legible over both the brightest
  and darkest parts of the world, with intentional styling rather than default
  unstyled engine widgets.
- **Honest media capture:** Screenshots and trailers run on the default graphics
  preset and live lighting — no capture-only color grades or hidden props.

## Visual Review Discipline

Every presentation pass ends with:

1. **Before-and-after 1080p screenshots** of the same scene at **default
   gameplay distance AND close up** (`tools/screenshot.gd` / `tools/shots.gd`),
   saved outside the repo and inspected directly.
2. **Asset audit pass:** `godot --headless --path . -s res://tools/asset_audit.gd`
   with `meshes/generate_lods=true` and `size_m` drift ≤ 20%.
3. **Credits & Game Bible update:** every added/derived asset credited with
   exact changes, and any new visual decision recorded in `docs/GAME_BIBLE.md`.

## Out of Scope for Presentation Passes

Presentation passes improve readability, lighting, materials, models, VFX, and
UI clarity. Do not silently redesign core gameplay rules, physics, economy, or
save formats inside a visual pass.
