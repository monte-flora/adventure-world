#!/bin/sh
# Runs the Godot tests headless, then boots the game for 2 s and fails on any script error.
#   sh shadowfall/tools/run_tests.sh [--only=caves]
# Without --only: one Godot a test file, as many side by side as there are processors (JOBS=n to set it), each with its
# own save folder. The art and tools tests write to the same files, so they go one after the other.
# PART=2/3: only the second third of the files (GitHub runs the three parts at the same time).
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
GODOT=${GODOT:-godot}
"$GODOT" --headless --path "$here" --import >/dev/null 2>&1 || true
if [ $# -gt 0 ]; then
  "$GODOT" --headless --fixed-fps 60 --path "$here" res://tests/run_tests.tscn -- "$@"
else
  out=$(mktemp -d); export here GODOT out
  files=$(cd "$here" && find . -name 'test_*.gd' -path '*/tests/*' -not -path './.godot/*' -not -path './build/*' -not -path './levels/*' -not -path './addons/*' | sed 's#^\./##' | sort)
  if [ -n "${PART:-}" ]; then files=$(echo "$files" | awk -v k="${PART%/*}" -v n="${PART#*/}" 'NR % n == k % n'); fi
  serial=$(echo "$files" | grep -E '^(art|tools)/' | tr '\n' ' '); export serial
  { echo serial; echo "$files" | grep -vE '^(art|tools)/'; } |
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 sh -c '
      [ "$1" = serial ] && set -- $serial
      for f in "$@"; do
        log=$out/$(echo "$f" | tr / _).log
        mkdir -p "$log.home"
        HOME=$log.home XDG_DATA_HOME=$log.home "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path "$here" res://tests/run_tests.tscn -- --only="$f" >"$log" 2>&1 && touch "$log.ok"
        cat "$log"
      done' sh
  bad=0
  for f in $files; do
    [ -f "$out/$(echo "$f" | tr / _).log.ok" ] || { echo "FAILED: $f" >&2; bad=1; }
  done
  ran=$(cat "$out"/*.log | sed -n 's/^\([0-9]*\) passed, .*/\1/p' | awk '{s += $1} END {print s + 0}')
  all=$(cd "$here" && cat $files | grep -c '^func test_')
  echo "$ran of $all tests passed"
  [ $bad = 0 ] && [ "$ran" = "$all" ] || exit 1
fi
log=$("$GODOT" --headless --path "$here" --quit-after 120 2>&1)
echo "$log"
if echo "$log" | grep -E "SCRIPT ERROR|^ERROR|Parse Error" >/dev/null; then
  echo "Boot printed an error." >&2
  exit 1
fi
echo "$log" | grep -q "Shadowfall boot" || { echo "Boot didn't run." >&2; exit 1; }
