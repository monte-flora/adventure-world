#!/bin/sh
# Difficulty runs, one place at a time (headless, short jobs, so other heavy jobs get their turn):
#   sh shadowfall/tools/playtest/tries.sh SKILL "SEEDS" [PLACE...] >> log
# SKILL avg|pro|route (route: endless hearts, only "can the robot get through?"); PLACE: part of a cave file name, castle1..castle5 or throne (default: every place).
# Prints playtest.gd's line per place and seed: "ok/FAIL  hits N  ko N" (tries = ko + 1).
# MINUTES: the time limit per place (default 4). HEAVY (optional) wraps each job, e.g. HEAVY=~/local-art-test/tools/heavy.sh
here=$(cd "$(dirname "$0")/../.." && pwd)
skill=$1; seeds=$2; shift 2
[ $# -gt 0 ] || set -- $(cd "$here/../levels" && ls caves/*.txt secret/*.txt stone/*.txt shadow/*.txt v3/*.txt | sed 's/\.txt$//') castle1 castle2 castle3 castle4 castle5 throne
for place in "$@"; do
  for s in $seeds; do
    ${HEAVY:-} "${GODOT:-godot}" --headless --fixed-fps 60 --audio-driver Dummy --path "$here" \
      res://tools/playtest/playtest.tscn -- --skill="$skill" --seed="$s" --only="$place" --minutes="${MINUTES:-4}" --out="${OUT:-/tmp/shadowfall_tries}" 2>&1 \
      | grep -E "^  (avg|pro|kid|route) |^    log|SCRIPT ERROR" | sed "s/^/seed $s/"
  done
done
