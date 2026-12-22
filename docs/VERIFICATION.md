# Verification Plan

Verification starts at deterministic, fast checks and climbs to real-input runs,
visual review, and human playtesting. See `docs/ARCHITECTURE.md` for the full
verification pyramid.

## Verification Matrix

| Change type | Required proof | Tool / location | Typical speed |
|---|---|---|---|
| Any code or doc edit | Format, lint, layer/save/comment/privacy/UID rules, strict parse, headless tests | `sh tools/check.sh` | seconds |
| Core rules / data / saving | Headless integration & property-style tests (isolated test save path) | `tests/test_*.gd` via `tests/run_tests.gd` | seconds |
| Lockstep / deterministic sim (if used) | Identical seed + command stream produces identical `state_hash()` | `tests/test_sim.gd` | seconds |
| Controls, UI, or bug fix | Real `InputEvent` playthrough assertions (`ErrorSpy` logs 0 errors) | `tools/playthrough_input.gd`, `tests/test_playthrough.gd` | seconds |
| 3D models & materials | Clean provenance scan, manifest `size_m` within 20% of real AABB, LODs enabled, no `*_vehicle` nodes | `tools/blender/gltf_provenance_scan.py`, `tools/ensure_lods.py`, `tools/asset_audit.gd`, `tests/test_assets.gd` | seconds |
| Visuals, lighting, camera, UI polish | 1080p before/after screenshots at **default gameplay distance AND close up**, reviewed directly | `tools/screenshot.gd`, `tools/shots.gd` | ~10 s |
| Performance / scene scale | 1080p frame-time probe (`avg_fps`, `p50`, `p95`, `p99`, worst ms, draw calls) | `tools/perf_probe.gd` | 5–20 s |
| Trailers & promo clips | Fixed-fps Movie Maker capture on default preset + ffmpeg export check (size, resolution, fps, `yuv420p`, `faststart`) | `tools/record_trailer.gd`, `tools/video_assemble.py check` | varies |
| Game feel & fun | Human playtest; log concrete moments in `docs/GAME_BIBLE.md` Fun / not-fun log | `godot --path .` | human |

## Standing Verification Rules

1. **Drive the real game with real input before saying it works.** Synthetic
   method calls can pass while mouse picking, focus, or key handling are broken.
2. **Every bug becomes a real-input test.** Reproduce the failure with real
   `InputEvent`s (or a deterministic sim test for pure logic bugs) before fixing
   it, and keep the test in `tests/`.
3. **Look at screenshots yourself at both scales.** Always inspect gameplay
   distance first (readability) and close-up second (fidelity) using before/after
   grids. Never ship a model or visual change without looking at the rendered
   output.
4. **Fix trailer defects in the live game.** If a capture exposes a bug, scale
   error, or visual glitch, fix the owning game system and add a test — never
   hide or fake around it in capture scripts.
5. **Never touch the player's real save.** Tests, screenshot harnesses,
   perf probes, and capture scripts must redirect `SaveStore.default_path` to a
   scratch path.
