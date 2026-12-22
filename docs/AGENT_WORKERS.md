# Parallel Agent Workers with LangSpan

How to run multiple AI coding agents in one shared checkout without clobbering
each other's work or failing the landing gate.

## Roles

- **Lead:** defines scopes, prepares briefs (common + scope), reviews each
  worker's report and visual/test proof, resolves collisions, and lands commits
  oldest-first (`langspan land`). Only the lead pushes to the remote when
  approved by the owner.
- **Worker:** works strictly inside its assigned scope, runs the full gate
  (`sh tools/check.sh`), writes a report with proof, and hands off via
  `langspan commit --mine --handoff` (never landing or pushing).

## Non-Negotiable Worker Rules

1. **Commit only your own lines:** use `langspan commit --mine --handoff ...`.
   **Never** run plain `git add`, `git commit`, `git stash`, `git checkout`,
   `git reset`, or `git restore` — other agents' uncommitted work lives in the
   same working tree.
2. **Own your filenames:** give every worker its own new test file
   (`tests/test_<scope>.gd`) and its own script/tool filenames so workers never
   race on the same new file.
3. **Insert mid-file in shared lists:** in append-heavy shared files
   (`assets/models/manifest.json`, `assets/CREDITS.md`, `docs/GAME_BIBLE.md`,
   `docs/INDEX.md`), insert new blocks **in the middle of the file** right after
   an existing entry of the same category — **never at end-of-file**. Two
   workers appending at EOF merge into one hunk that LangSpan cannot split.
4. **Re-read before editing:** if a shared file is held by another session, wait
   briefly or work on another file, then re-read the file right before editing.
5. **Run the full gate before handoff:** run `sh tools/check.sh` in full (not
   quick-only, no skipped slow tests). Format only files you created or edited
   (`gdformat <your files>`), never `gdformat .`.
6. **Never sign up for services** or download paid/unclear-licence assets.
   Treat any pre-downloaded files as untrusted (inspect with `python3 -I` or
   Blender, never execute).
7. **Commit generated sidecars:** after adding a `.gd`, `.gdshader`, or asset,
   run `godot --headless --path . --import` and make sure the `.uid` / `.import`
   files are included in your commit and listed in your report.

## Lead Review & Landing Sequence

1. Read the worker's report (`<report_path>`).
2. Inspect visual proof yourself (1080p gameplay-distance and close-up
   before/after screenshots) and check that every generated asset, `.import`,
   and `.uid` file made it into the worker's commit.
3. Verify the full gate passed with zero skipped slow tests.
4. Land worker commits **oldest-first** so later commits rebase cleanly on top
   of earlier ones.

## Common-Brief Template

Save one copy per batch (e.g. in your scratchpad as `common.md`) and prepend it
to every worker's scope brief:

```markdown
You are working on <GAME_NAME> in the SHARED checkout at <REPO_PATH>. Other
agents edit this same checkout concurrently; LangSpan coordinates them. Read
CLAUDE.md, docs/GAME_BIBLE.md, and docs/STUDIO_LESSONS.md first.

Rules:
- After adding a class_name or new .gd/.gdshader file, run:
  `godot --headless --path . --import` and keep the generated .uid file.
- Warnings are errors: type every variable and loop variable, avoid integer
  division, shadowed names, unused arguments, and lines > 100 chars.
- No plain comments: only `##` doc comments or `# WHY: <reason>`.
- Format ONLY files you created or changed (`gdformat <your files>`).
- Put tests in your own test file (`tests/test_<scope>.gd`).
- Shared files (manifest.json, CREDITS.md, GAME_BIBLE.md, INDEX.md): insert
  your entries MID-FILE next to a related entry (specified in your scope
  brief), NEVER at end-of-file. Re-read shared files right before editing.
- NEVER run plain `git add`, `git commit`, `git stash`, `git checkout`,
  `git reset`, or `git restore`. Never push or land. Never sign up for services.
- Before handoff, run the FULL gate: `sh tools/check.sh` (or
  `langspan check --mine -- sh tools/check.sh` if peers have uncommitted work).
- Commit only your own lines and hand off:
  `langspan commit --mine --handoff <LEAD_SESSION_ID> --report <REPORT_PATH> -m "<what changed in the game>"`
```

## Scope-Brief Template

Append this per worker:

```markdown
## Scope: <short_name>

**Goal:** <1–3 sentences describing the concrete outcome.>

**Files you own (create/edit freely):**
- `scripts/<layer>/<your_script>.gd`
- `tests/test_<scope>.gd`

**Shared-file insertion points (insert mid-file, never EOF):**
- `assets/models/manifest.json`: insert directly after `"<anchor_role>"`
- `assets/CREDITS.md`: insert directly after `<anchor_row>`
- `docs/GAME_BIBLE.md`: update only `<section_name>`

**Proof required:**
- Headless tests in `tests/test_<scope>.gd` (including real-input tests where
  applicable) passing under the full `sh tools/check.sh` gate.
- 1080p before/after screenshots at default gameplay distance AND close-up saved
  to `<SCRATCH_SHOTS_DIR>` (never committed to the repo). Inspect them yourself
  and reject anything broken or unreadable before handing off.

**Report path:** `<SCRATCH_DIR>/<scope>_report.md`
Include:
1. Summary of what was built or changed.
2. Every file created or modified (including `.uid`, `.import`, and assets).
3. Exact commands run and full gate result.
4. Paths to screenshots / proof artifacts and what you observed in them.
5. Anything left undone, uncertain, or needing lead review.
```

## LangSpan Upkeep

- Set `"retention_days"` in `~/.local/state/langspan/config.json` so old session
  state expires automatically.
- Roughly monthly, **with the coordinator stopped**, delete
  `~/.local/state/langspan/promotion-proof/cargo-target.noindex` (it can grow to
  40+ GB over active multi-agent runs).
- Upgrade periodically with:
  ```sh
  brew update && brew upgrade langspan
  ```
