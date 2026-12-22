# Game Bible: Silent Night

The living source of truth for what the game *is* and how it should *feel*.
Every session reads this. Update it whenever we learn something about the fun.

## Audience and tone

Teens and adults who like slow, tactical shooters. **Everything is played dead straight.** The
town takes its bylaws seriously. The elves treat a marching drummer and a gift-wrapped charge
as standard equipment. Let the player see what the joke does. Keep urgent calls clear and save
banter for moments when everyone is safe. Violence is serious, with no gore. Never use another game's name in the
game or its marketing.

## Core fantasy

You are Alder, one of four elf operators. Santa is tied to a chair somewhere in a dark house. You
choose how to get in, and once you are in, every door is a decision.

## Story

Every December 24, one man breaks into about two billion homes. Nearly always, nobody wakes up.
When it goes wrong, someone has to go in and get him.

- **The Silent Night Unit.** The North Pole's hostage rescue team, on standby one night a year. Toys
  are made upstairs. They train downstairs. "Silent night" is the radio call that means he is out,
  alive, and nobody saw us. In 61 years they have never failed to send it. Past calls: dogs,
  homeowners with shotguns, and a stuck flue in 1974 that nobody discusses.
- **The Burgermeister.** The mayor has arrested Santa on two billion counts of breaking and
  entering. He signed the warrant himself. His peaked cap bears the key to the city.
- **The town watch.** Seven guards with painted wooden faces. Some think this is kidnapping.
  One of them has a kid who left a light on. They still watch the doors.
- **Santa’s defense.** They left him cookies.
- **Later missions.** Each one is another house where the visit went bad.

Callsigns: Alder (player) and Juniper are Alpha. Birch and Hale are Bravo. Command is North Pole
Actual. The elves are adult operators with real proportions and pointed ears under the helmet. Santa
is unarmed, exhausted, and kinder to his captors than they deserve.

## Core loop

1. **Plan.** Pick a way in for each team on the floor plan.
2. **Enter.** Rope down the chimney, swing in off the eaves, pry a sash, pick, kick or blow a door.
3. **Find Santa.** He is in one of three rooms, chosen each time. Light and noise decide who notices.
4. **Walk him out** to the sleigh at the tree line.
5. **Debrief**, then straight back to the board.

## Controls

| Action | Key |
|---|---|
| Move, hurry, crouch | WASD, Shift, C or Ctrl |
| Lean | Q, E |
| Fire, aim, reload, fire mode | Left mouse, right mouse, R, X |
| Use: pick, pry, open, cuff, untie | F |
| Kick a door, smash a window | V |
| Place a charge, go code | B, T |
| Flashbang | G |
| Night vision, weapon light | N, L |
| Juniper: hold or follow, breach this door | H, Z |
| Pause, tuning menu | Esc, F1 |

## Feel targets

- **Exposed:** a lit person in front of a captor is noticed in under a second. In the dark behind
  glass you have more than five.
- **Lethal both ways:** two or three hits put anyone down.
- **Coordinated:** one go code sets off every charge and Bravo's entry together.
- **On a clock:** once they know, Santa has 95 seconds.
- **Recovery:** from a failed mission to planning the next one in about four seconds.

## Look rules

- Night, snow and lantern light. Dark rooms are really dark; night vision is the answer to them.
- Real materials with real wear. Red and white only on the Unit's kit, Santa and the tree.
- No floating markers, crosshair or minimap. The rifle's sight is the crosshair.

## Current priorities

1. [x] One full mission, seven ways in, playable from planning to debrief
2. [x] F1 menu with every tuning value
3. [x] Bot that wins missions with real key and mouse input, run by the tests
4. [ ] Playtest by a person and tune the feel
5. [ ] Recorded voices (subtitles only for now)
6. [ ] A second house

## Studio rules (apply to every game)

Defaults learned from earlier games. Full rules with reasons live in
[STUDIO_LESSONS.md](STUDIO_LESSONS.md). They hold unless we explicitly decide
to override one for this game.

- **Clean free commercial-licence assets only.** Only CC0 or CC BY (never paid,
  non-commercial, unclear, or ripped from commercial games). Run provenance
  checks (`tools/blender/gltf_provenance_scan.py`) on every download in its own
  empty folder, inspect with `python3 -I` (never execute), log credits in
  `assets/CREDITS.md` and dimensions in `assets/models/manifest.json`, and audit
  with `tools/asset_audit.gd`. Keep a rejected-uploader list below.
- **Audio and TTS.** Use free-licence audio packs and open-licence TTS (verified
  CC0/Public Domain models) only; never commercial TTS or OS voices (such as
  macOS `say`).
- **No private names in the repo.** The repo is public. Never put private names
  (family, real people) in code, docs, commits, or assets. Private words live in
  `~/.config/<game>/private-words` (mode `600`) or a gitignored `.private-words`;
  `tools/check_project.py` fails if any appears or if both files are missing
  (except in CI).
- **Real-input verification and visual review.** Drive the real game with real
  input before saying it works, and turn every bug into a real-input test. Review
  1080p screenshots at default gameplay distance AND close up (with before/after
  grids), and look at them yourself. Fix trailer defects at their live-game owner.
- **Never commit videos; never publish without approval.** Keep video captures
  outside the repo (gitignored). Never publish a trailer or release without the
  owner's approval.
- **Read back before building.** Say your understanding of a new design back in
  plain words, and wait for a yes, before building it.
- **Fun first.** Build the core loop before polish. For a new mechanic, make 3–5
  quick prototypes in `prototypes/`, pick the winner by playtesting, then delete
  the rest.
- **Debug menu early.** Add a debug menu with live sliders for feel numbers as
  soon as there is something to tune.
- **Tests never touch the real save.** Tests and capture scripts point
  `SaveStore.default_path` at a scratch file, never the player's real save.
- **Learn from open-source games.** Study open-source games in the same genre
  for mechanics and presentation, but never copy names, art, units, or maps — a
  genre reference is never a licence to recreate a specific game.
- **Multi-agent discipline.** In shared checkouts with LangSpan, follow
  [AGENT_WORKERS.md](AGENT_WORKERS.md): workers commit only their own lines
  (`langspan commit --mine --handoff`), use distinct test/script filenames,
  insert mid-file in shared lists, and run the full gate before handoff.
- **Commit and push after each finished step**, when the owner has allowed pushing.
- **Offer to launch the game.** In the Godot editor on a Mac, ⌘B runs the
  project and ⌘R runs the current scene. From the terminal, run `godot --path .`.
  Offer to launch the game after each change.

## Rejected asset uploaders (per-game provenance log)

Record any uploader or source rejected during provenance screening so no one
re-evaluates them later.

| Source / Uploader | Date | Reason rejected |
|---|---|---|
| | | |

## Fun / not-fun log

Write down what you noticed while playing. Be specific: what happened, where, and what you expected.

| Date | Fun 😀 or not 😕 | What happened | What we changed |
|---|---|---|---|
| 2026-12-21 | not 😕 (bot) | Captors spotted and killed anyone who walked up to a window in about a second | Dark glass hides you, captors react slower and hit less |

## Words we've learned

Ask the agent to explain any Godot or game-dev term whenever it comes up. Add new ones here.

- **Physics tick**: Godot updates physics 60 times a second.
- **Node**: one building block in Godot. Scenes are trees of nodes.
- **Scene**: a saved group of nodes you can reuse.
- **Navigation mesh**: the invisible floor map that tells characters where they can walk.
- **Global illumination (GI)**: light that bounces off walls and floors, saved ahead of time.

## How we build (iterative workflow)

- **Fun first.** Ask "is this fun?" after every change. If not, say exactly why.
- **Prototypes, not perfection.** For a new mechanic, build 3–5 quick prototypes
  in `prototypes/` and playtest them all. Keep the winner and delete the rest.
- **Show, don't tell.** Play, then describe the exact moment: "when I land the
  second jump, it bounces 4 times and feels sluggish." Screenshots, screen
  recordings, or reference clips help.
- **Detailed feedback beats vague feedback.** "Make it better" is weak.
  "The camera lags behind sharp turns" is great.
- **Keep going until it feels right.** Iterate on one thing at a time with
  the debug menu sliders, then save the good numbers.
- **Coordinate parallel agents.** Use one agent at a time unless tasks are
  independent, and follow `docs/AGENT_WORKERS.md` when sharing a checkout.
