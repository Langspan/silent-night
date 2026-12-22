# Silent Night

A deadpan, realistic first-person tactical shooter in Godot 4 (typed GDScript): four elf
operators rescue Santa from a dark house. Not published yet, but written to be public.

@docs/GAME_BIBLE.md

## Core rules

Rules are checks first. Prose is only for what no tool can enforce, and each
`[judgment]` rule is a candidate to become a check (see "Corrections").

1. **Done means `tools/check.sh` passes.** Format, lint, strict types, project rules and headless tests. A Stop hook blocks finishing while it fails. Never weaken a check to get green; fix the root cause. [check: tools/check.sh, Stop hook, pre-commit, CI]
2. **Prove it works with real input and visual review.** Write or extend a test in `tests/` first; every bug becomes a real-input test. Drive the real game before saying it works, and inspect gameplay-distance and close-up screenshots yourself (`tools/screenshot.gd`). [check: tests/, judgment for feel and visuals]
3. **Respect the layers.** `scripts/core` (plain data/logic, no nodes) ← `scripts/gameplay` ← `scripts/ui` ← `scenes`. `prototypes/` is never imported by game code. For lockstep-ready games, keep `scripts/core` integer-only and deterministic. [check: tools/check_project.py]
4. **Saves only through `SaveData` + `SaveStore`.** No other file I/O for progress. [check: tools/check_project.py]
5. **No plain comments.** Names and tests explain code. Use `##` doc comments for APIs, or `# WHY: <reason>` for truly non-obvious intent. A comment that excuses a hack means fix the hack. [check: tools/check_project.py]
6. **Small, focused changes; fun first.** One idea per change, keep the game playable after every change, core loop before polish. For a new mechanic, build 3–5 scrappy variants in `prototypes/`, pick the winner by playtesting, and delete the rest. [judgment]
7. **Clean, free commercial-licence assets only.** Only CC0 or CC BY (never paid, non-commercial, unclear, commercial-game rips, commercial TTS, or OS voices). Check provenance before import (`tools/blender/gltf_provenance_scan.py`), log credits in `assets/CREDITS.md` and dimensions in `assets/models/manifest.json`, and never commit videos. [check: tools/asset_audit.gd, judgment for provenance]
8. **The Game Bible is the source of truth.** Read `docs/GAME_BIBLE.md` first; record design decisions, audience/tone, and play feedback there. Follow `docs/STUDIO_LESSONS.md`, and in shared multi-agent checkouts follow `docs/AGENT_WORKERS.md` (`langspan commit --mine`). [judgment]

## Commands

```sh
sh tools/check.sh                                  # the gate (run before saying done)
godot --path .                                     # play the game
godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd   # tests only
godot --path . -s res://tools/screenshot.gd -- /tmp/shots              # 1080p shots
godot --headless --path . -s res://tools/asset_audit.gd                # audit models
godot --headless --fixed-fps 60 --path . -s tools/bot_run.gd -- chimney guest_window 1 3   # bot plays
godot --path . -s tools/look_house.gd -- /tmp/shots    # room and cast shots; add bake after moving walls
gdformat scripts tests prototypes                  # auto-format (also runs after edits)
tools/setup.sh                                     # one-time: dev tools + git hooks
```

After adding a `class_name` or a new `.gd`/`.gdshader` file, run
`godot --headless --path . --import` once so Godot updates its class cache and
generates the `.uid` sidecar file.

The `godot` MCP server can also run the game (`run_project`, `get_debug_output`, `stop_project`).

## Where things go

- `scripts/core/` data and rules: `SaveData`, `SaveStore`, tuning Resources (and deterministic sim if used).
- `scripts/gameplay/` player, world, view logic. `scripts/ui/` HUD, menus, debug menu.
- `scenes/` `.tscn` files. Main scene: `scenes/main.tscn`.
- `prototypes/<mechanic>_<letter>/` throwaway experiments, each with its own scene.
- `tests/test_*.gd` extend `TestCase`, and methods named `test_*` run automatically.
- Tunable feel numbers live in a Resource with `@export_range` so the debug menu can change them live.
- Third-party assets are logged in `assets/CREDITS.md` (with licences in `assets/licenses/`) and `assets/models/manifest.json`.
- Details: `docs/STUDIO_LESSONS.md`, `docs/ARCHITECTURE.md`, `docs/VERIFICATION.md`, `docs/PRESENTATION_STANDARD.md`, `docs/AGENT_WORKERS.md`.

## Working with us

- Prompts may be spoken by voice or short. Work out the intent, make the change,
  then explain in plain words what changed and how to try it. Offer to launch the
  game after each change. Ask only when a choice really matters.
- Load skills from `.claude/skills/`, starting with `router`, which picks the
  right ones for the task (physics, feel, camera, UI, testing, and more).
- If a Godot or game-dev term comes up, explain it in one plain sentence and add
  it to "Words we've learned" in the Game Bible.
- Follow `docs/STUDIO_LESSONS.md` and the "Studio rules" in the Game Bible: they
  are defaults from earlier games (a game's own Game Bible may override a default
  when decided explicitly).
- For parallel agents in one shared checkout, follow `docs/AGENT_WORKERS.md`.
- Commit messages say what changed in the game ("Make camera zoom smoother").
  Never publish a trailer or release, or push to a remote, without the owner's
  approval.

## Corrections

When we correct you, make it stick, preferring options in this order:
1. A check (lint rule, `check_project.py` rule, or test) so it can't happen again.
2. An update to `docs/GAME_BIBLE.md` (feel targets, fun/not-fun notes).
3. A project skill in `.claude/skills/` for a repeatable workflow.
4. Only then, a new line here. Keep the core rules at 8 or fewer, with any extra
   checked by `tools/check_project.py`.
