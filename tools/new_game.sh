#!/usr/bin/env bash
# WHY: starts a new game from this template in one step, so nothing gets missed.
# Usage: tools/new_game.sh <dir> "<Game Name>"   (a relative dir becomes a sibling of the template)
set -euo pipefail
if [ $# -ne 2 ] || [ -z "$2" ]; then
  echo "Usage: tools/new_game.sh <dir> \"<Game Name>\"" >&2; exit 1
fi
TEMPLATE="$(cd "$(dirname "$0")/.." && pwd)"
case "$1" in /*) DEST="$1" ;; *) DEST="$(dirname "$TEMPLATE")/$1" ;; esac
NAME="$2"
if [ -e "$DEST" ]; then echo "$DEST already exists. Pick another folder." >&2; exit 1; fi

mkdir -p "$DEST"
rsync -a --exclude .git --exclude .godot --exclude .private-words "$TEMPLATE/" "$DEST/"

export NAME
python3 - "$DEST" <<'PY'
import os, re, sys
from pathlib import Path
dest, name = Path(sys.argv[1]), os.environ["NAME"]
slug = re.sub(r"[^a-z0-9._-]+", "-", dest.name.lower()).strip("-") or "game"
quoted = name.replace("\\", "\\\\").replace('"', '\\"')
pg = dest / "project.godot"
pg.write_text(re.sub(r'^config/name=".*"$', f'config/name="{quoted}"', pg.read_text(), count=1, flags=re.M))
cp = dest / "tools" / "check_project.py"
if cp.exists():
    cp.write_text(re.sub(r'^GAME_SLUG = ".*"$', f'GAME_SLUG = "{slug}"', cp.read_text(), count=1, flags=re.M))
for rel, old in [("CLAUDE.md", "# New Game"), ("README.md", "# New Game"),
                 ("docs/GAME_BIBLE.md", "# Game Bible: New Game")]:
    p = dest / rel
    lines = p.read_text().splitlines(keepends=True)
    if lines and lines[0].rstrip("\n") == old:
        lines[0] = old.replace("New Game", name) + "\n"
    p.write_text("".join(lines))
PY

SLUG="$(basename "$DEST" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/-/g; s/^-*//; s/-*$//')"
cd "$DEST"
git init -q
echo "Created $DEST for \"$NAME\"."
echo "Next:"
echo "  cd \"$DEST\""
echo "  mkdir -p ~/.config/${SLUG} && printf '<private name>\\n' > ~/.config/${SLUG}/private-words && chmod 600 ~/.config/${SLUG}/private-words"
echo "  tools/setup.sh && sh tools/check.sh"
echo "  Put the repo URL in CLAUDE.md, then fill in docs/GAME_BIBLE.md."
