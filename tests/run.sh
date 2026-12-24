#!/bin/bash
# Startet unabhängige Testteile gleichzeitig. Aufruf: tests/run.sh [drive] [world] [quests] ...
cd "$(dirname "$0")/.." || exit 1
mkdir -p out/log
touch out/.gdignore
[ $# -eq 0 ] && set -- parse drive world quests game pad touch audio race fahrzeuge flotte piste hitch fauna dorf hof radio attract duo rast
godot --headless --path . --import >/dev/null 2>&1
jobs=()
for t in "$@"; do
  case $t in
    drive) for p in stand shake hill turn trailer brems "gelaende mud80" "gelaende mud100" "gelaende sand75" "gelaende sand100" "gelaende hill16" "gelaende hill20" "gelaende hill24"; do jobs+=("drive $p"); done ;;
    quests) for p in delivery,winch medicine,passenger breakdown,animal trailer patrol festnahme jagd search,project safari kombi,scheu garage gebiet offroad schule stellen_mud stellen_sand stellen_hill wendung,sterne; do jobs+=("quests $p"); done ;;
    fahrzeuge) jobs+=("fahrzeuge regeln"); for k in gelaende motorrad safari pickup bus berge; do jobs+=("fahrzeuge $k"); done ;;
    flotte) for k in motorrad safari pickup bus berge; do for p in delivery,winch,medicine,passenger breakdown animal trailer patrol search,project,safari offroad; do jobs+=("quests $p 11 $k"); done; done ;;
    piste) for k in gelaende motorrad safari pickup bus berge; do jobs+=("piste $k"); done ;;
    hitch) for p in 0 1; do jobs+=("hitch $p"); done ;;
    dorf) for p in 3 7; do jobs+=("dorf $p"); done ;;
    *) jobs+=("$t") ;;
  esac
done
rm -f out/log/*.txt
# Nicht mehr Prozesse als Kerne, sonst laufen lange Teile ins Zeitlimit
max=$(sysctl -n hw.ncpu 2>/dev/null || nproc)
for j in "${jobs[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "$max" ]; do sleep 0.2; done
  # shellcheck disable=SC2086
  godot --headless --fixed-fps 60 --path . res://tests/runner.tscn -- $j >"out/log/${j// /_}.txt" 2>&1 &
done
wait
bad=0
for f in out/log/*.txt; do
  if grep -q "== BESTANDEN" "$f" && ! grep -q "SCRIPT ERROR" "$f"; then echo "bestanden  $(basename "$f" .txt)"; else echo "FEHLER     $(basename "$f" .txt)"; bad=1; fi
done
exit $bad
