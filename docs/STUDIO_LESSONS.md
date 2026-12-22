# Studio Lessons

Concrete engineering, asset, verification, and workflow rules carried forward
from earlier studio games. Each rule is a default for new games unless a game's
own `docs/GAME_BIBLE.md` explicitly overrides it.

## Assets, Licensing & Provenance

1. **Clear free commercial licences only.** Use only CC0 or CC BY assets in public repos — never paid packs, non-commercial (`NC`), unclear licences, or assets extracted from commercial games or paid packs; log every asset in `assets/CREDITS.md` (title, author, URL, licence, exact changes), keep licence texts in `assets/licenses/`, and register 3D models in `assets/models/manifest.json`.
   - *Why:* One unclear or ripped asset poisons a public repository's legal standing and forces expensive replacement later.
2. **Run a full provenance check on every downloaded model.** Before importing from Sketchfab or any community site, read the uploader's profile and the model description, rejecting "made for `<game>`" or commissioned work, and scan the glTF/GLB's internal node, material, and texture names with `tools/blender/gltf_provenance_scan.py` for rip markers (Arma `_co`/`_nohq`, War Thunder `vehicle#`/`blister`, SketchUp `Color_B08`, Unreal `SK_*_LOD0`/`t_wep_*`, other game names, `AnyConv_com__*`); record rejected uploaders in the Game Bible. A genre reference is never a licence to recreate a specific game.
   - *Why:* Community platforms routinely host commercial-game rips mislabelled as CC BY, and internal names catch them immediately.
3. **Treat every downloaded file as untrusted.** Extract each download into its own new empty directory, inspect metadata with `python3 -I` (isolated mode) or headless Blender import, and never execute anything inside a downloaded archive.
   - *Why:* Isolating downloads prevents accidental script execution, path-traversal overwrites, or cross-contaminating files between sources.
4. **Derive ("kitbash") from committed CC donors when no clean model exists, and verify real-world dimensions.** Combine already-committed CC donor geometry with original parts, credit every donor and exact changes, and check key proportions (guns, barrels, launchers, masts, wheels) against published dimensions before shipping.
   - *Why:* Unchecked proportions slip easily into silhouettes (an early self-propelled gun shipped with a barrel twice its hull length before dimension checks caught it).
5. **Free audio packs and open-licence TTS only.** Use CC0/CC BY sound packs and open-licence TTS with verified CC0 or Public Domain voice models (such as audited Piper voices); never use commercial TTS, non-commercial/unknown-licence voice datasets, or OS voices (such as macOS `say`).
   - *Why:* Commercial and OS voices carry redistribution restrictions that break open/commercial shipping.
6. **Follow one 3D model pipeline and audit it automatically.** Standardize on `1 unit = 1 meter`, Y-up, `+Z` forward (rotated `PI` around Y in Godot for `-Z` forward), ground origin (`min_y = 0`), named child parts for aiming/animation (e.g. `Hull`/`Turret`/`Gun`/`Muzzle`), LOD0/LOD1 triangle budgets plus a low-poly voxel shadow proxy (`ShadowProxy`), Godot `.import` LOD/shadow flags (`tools/ensure_lods.py`), and `tools/asset_audit.gd` verifying manifest `size_m` against real instantiated AABB within 20%.
   - *Why:* Consistent orientation, scale, LODs, and shadow proxies keep draw calls fast and prevent giant or floating assets from entering scenes.
7. **Never name a glTF or Blender mesh node `*_vehicle`.** Avoid the `_vehicle` suffix on any exported mesh or node name (checked by `tools/asset_audit.gd` and `tools/blender/mesh_kit_lib.py`).
   - *Why:* Godot 4's glTF importer automatically converts `*_vehicle` nodes into `VehicleBody3D` physics rigidbodies, breaking transforms and scene trees.
8. **Preserve centimeter-scaled skinned armatures on import.** When FBX-derived GLBs store a `0.01`-scaled `Armature` with compensating inverse-bind matrices, do not blindly apply scale in Blender; measure skinned bounds through `global_rest * bind_pose` (`tools/asset_audit.gd`).
   - *Why:* Applying scale to a rigged armature without rescaling bone rest and animation tracks destroys skinning and animations.

## Verification, Visual Review & Media

9. **Verify with real input and dual-scale visual review.** Drive the real game with real `InputEvent`s (`tools/playthrough_input.gd`) before saying a feature works, turn every bug into a real-input test, and inspect 1080p screenshots at both default gameplay distance AND close up (`tools/screenshot.gd`, before/after grids) yourself. Treat any defect seen in a trailer or showcase as a live-game defect and fix it at its owner with a test.
   - *Why:* Headless state assertions miss visual, framing, and input-routing bugs, and patching around defects in capture scripts leaves the shipped game broken.
10. **Capture media on the live game's default renderer.** Record screenshots and trailers on the verified default graphics preset and lighting with zero trailer-only visual overrides or hidden live props.
    - *Why:* Players judge honesty by comparing promotional media against what actually runs on screen.
11. **Never commit videos, and never publish without owner approval.** Keep all video renders and raw Movie Maker captures outside the repo (gitignored), check exports for resolution, fps, size, and `faststart` (`tools/video_assemble.py check`), and never publish a trailer or release without explicit owner approval.
    - *Why:* Video binaries bloat git history permanently, and external releases are irreversible.

## Codebase, Privacy & Engine Discipline

12. **Fail closed on private-words protection.** Store private names (family, real people) in `~/.config/<game>/private-words` (mode `600`) or a gitignored `.private-words`; `tools/check_project.py` fails if both are missing, except in CI (`CI=true`).
    - *Why:* Failing closed prevents detached checkouts, hooks, and landing gates from silently skipping privacy scans.
13. **Keep deterministic simulations integer-only in `scripts/core/`.** For lockstep-ready or replay-deterministic games, keep all simulation state in `scripts/core/` as plain data and integers (no nodes, no floats, no wall-clock time, no unseeded RNG), mutated only via serializable `Command` objects while view code only reads it, and guard it with a state-hash determinism test (flip `STRICT_DETERMINISTIC_CORE = True` in `tools/check_project.py`).
    - *Why:* Float drift, hidden node state, or view-layer mutations make lockstep multiplayer and reproducible replays impossible to retrofit later.
14. **Commit `.uid` sidecars alongside every script and shader, and never trust Godot's exit code alone.** Run `godot --headless --path . --import` after adding a `.gd`/`.gdshader` or `class_name`, commit the generated `.uid` file (enforced by `tools/check_project.py`), and scan Godot's stdout/stderr for `SCRIPT ERROR`, `^ERROR:`, `Parse Error`, and `Failed to load` (`tools/check.sh`).
    - *Why:* Godot exits `0` despite parse errors, and missing `.uid` files dirty clean checkouts during automated landing.
15. **Test native GDExtensions in a cold headless checkout first.** Before adopting any native addon, test `godot --headless --path . --import` with no `.godot/` cache and verify zero `ERROR:` log lines headless.
    - *Why:* Native addons can crash or log camera errors on cold CI/gate imports even when they appear to work in the GUI editor.
16. **Keep `tools/check.sh` snapshot-safe.** Run gates against the current working directory, and when reusing a working checkout's `.godot/` cache in a detached snapshot (`LANGSPAN_GATE_CHECKOUT` or pre-commit), strip `uid_cache.bin`, `editor/filesystem_cache*`, and dirty assets' imported entries.
    - *Why:* Reusing stale UID or asset caches leaks uncommitted changes from other sessions into isolated commit gates.

## Parallel Multi-Agent Workflow (LangSpan)

17. **Coordinate shared checkouts strictly through LangSpan.** Workers commit only their own lines (`langspan commit --mine --handoff`), never run plain `git add`/`commit`/`stash`/`reset`/`restore`, never sign up for services, use distinct test and script filenames per worker, insert entries mid-file in shared lists (`manifest.json`, `CREDITS.md`, `GAME_BIBLE.md`, `INDEX.md`) rather than appending at EOF, and run the full gate (`sh tools/check.sh`) before handoff; the lead reviews proof and lands commits oldest-first. See `docs/AGENT_WORKERS.md`.
    - *Why:* Shared-EOF edits merge into unsplittable hunks, plain git commands clobber peers' work, and skipping the full gate breaks landing.
18. **Build worker briefs from a common brief plus a scope brief.** Combine one shared "common" brief (repo rules, gate command, LangSpan discipline, shared-file rules) with a per-task scope brief naming owned files, insertion points, proof requirements, and report path (`docs/AGENT_WORKERS.md`).
    - *Why:* Standardizing briefs eliminates repeated mistakes across parallel workers while keeping each task focused and verifiable.
19. **Maintain LangSpan state on a monthly cadence.** Set `"retention_days"` in `~/.local/state/langspan/config.json`; roughly monthly, with the coordinator stopped, delete `~/.local/state/langspan/promotion-proof/cargo-target.noindex` (it grew to 42 GB in practice); upgrade with `brew update && brew upgrade langspan`.
    - *Why:* Unpruned build proof caches quietly consume tens of gigabytes of local disk space.
