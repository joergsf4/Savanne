#!/bin/bash
# Startet unabhängige Testteile gleichzeitig. Aufruf: tests/run.sh [drive] [world] [quests] ...
cd "$(dirname "$0")/.." || exit 1
mkdir -p out/log
touch out/.gdignore
[ $# -eq 0 ] && set -- parse drive world quests game pad touch audio race fauna dorf hof radio attract
godot --headless --path . --import >/dev/null 2>&1
jobs=()
for t in "$@"; do
  case $t in
    drive) for p in stand shake hill turn trailer; do jobs+=("drive $p"); done ;;
    quests) for p in delivery,winch medicine,passenger breakdown,animal trailer patrol; do jobs+=("quests $p"); done ;;
    dorf) for p in 3 7; do jobs+=("dorf $p"); done ;;
    *) jobs+=("$t") ;;
  esac
done
rm -f out/log/*.txt
for j in "${jobs[@]}"; do
  # shellcheck disable=SC2086
  godot --headless --fixed-fps 60 --path . res://tests/runner.tscn -- $j >"out/log/${j// /_}.txt" 2>&1 &
done
wait
bad=0
for f in out/log/*.txt; do
  if grep -q "== BESTANDEN" "$f" && ! grep -q "SCRIPT ERROR" "$f"; then echo "bestanden  $(basename "$f" .txt)"; else echo "FEHLER     $(basename "$f" .txt)"; bad=1; fi
done
exit $bad
