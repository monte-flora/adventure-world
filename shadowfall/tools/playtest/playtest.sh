#!/bin/sh
# The automated playtester (the kid model: kid_hands.gd): plays the game as a kid and as a pro, then builds
# docs/teen/playtest/report.html.   sh shadowfall/tools/playtest/playtest.sh [--skill kid|pro] [--only cave_name] [--headless]
# Silent (dummy audio). A window opens (it takes the screenshots); --headless skips them.
set -eu
here=$(cd "$(dirname "$0")/../.." && pwd)
root=$(cd "$here/.." && pwd)
GODOT=${GODOT:-godot}
skills="kid pro"
extra=""
win=""
while [ $# -gt 0 ]; do
  case "$1" in
    --skill) skills="$2"; shift 2 ;;
    --skill=*) skills="${1#--skill=}"; shift ;;
    --only) extra="$extra --only=$2"; shift 2 ;;
    --only=*) extra="$extra $1"; shift ;;
    --headless) win="--headless"; shift ;;
    *) extra="$extra $1"; shift ;;
  esac
done
out="$root/docs/teen/playtest/run"
mkdir -p "$out"
"$GODOT" --headless --path "$here" --import >/dev/null 2>&1 || true
for s in $skills; do
  echo "playtest: $s"
  SDL_AUDIODRIVER=dummy "$GODOT" $win --fixed-fps 60 --audio-driver Dummy --path "$here" \
    res://tools/playtest/playtest.tscn -- --skill="$s" --out="$out" $extra 2>&1 | grep -E "^  |playtest|SCRIPT ERROR" || true
done
python3 "$here/tools/playtest/report.py" --run "$out" --out "$root/docs/teen/playtest/report.html"
