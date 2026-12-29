#!/bin/bash
# Startet unabhängige Testteile gleichzeitig. Aufruf: tests/run.sh [drive] [world] [quests] ...
cd "$(dirname "$0")/.." || exit 1
mkdir -p out/log
touch out/.gdignore
[ $# -eq 0 ] && set -- parse drive world quests game pad touch audio race fahrzeuge flotte piste hitch fauna dorf hof radio attract duo rast einstieg aufbau bruecke verkehr wegesrand schaden bergung gangart steigen ellbogen wechsel
godot --headless --path . --import >/dev/null 2>&1
jobs=()
export TEST_LIMIT=150      # unter Volllast läuft alles etwa halb so schnell
for t in "$@"; do
  case $t in
    drive) for p in stand shake hill turn trailer schlingern brems "gelaende mud80" "gelaende mud100" "gelaende sand75" "gelaende sand100" "gelaende hill16" "gelaende hill20" "gelaende hill24"; do jobs+=("drive $p"); done ;;
    quests) for p in delivery,winch medicine,passenger breakdown,animal trailer patrol/0 patrol/1 patrol/2 festnahme/0 festnahme/1 festnahme/2 jagd search,project safari/0 safari/1 safari/2 kombi,scheu garage gebiet offroad schule stellen_mud stellen_sand stellen_hill wendung,sterne; do jobs+=("quests $p"); done ;;
    fahrzeuge) jobs+=("fahrzeuge regeln"); for k in gelaende motorrad safari pickup bus berge; do jobs+=("fahrzeuge $k"); done ;;
    flotte) for k in motorrad safari pickup bus berge; do for p in delivery,winch,medicine,passenger breakdown animal/0 animal/1 animal/2 trailer patrol/0 patrol/1 patrol/2 search,project safari/0 safari/1 safari/2 offroad; do jobs+=("quests $p 11 $k"); done; done ;;
    piste) for k in gelaende motorrad safari pickup bus berge; do jobs+=("piste $k"); done ;;
    hitch) for p in 0 1; do jobs+=("hitch $p"); done ;;
    einstieg) for p in plaetze ablauf; do jobs+=("einstieg $p"); done ;;
    world) jobs+=("world 7" "world 14 8" "world 20 15") ;;
    aufbau) for p in "logik" "platz 0 4" "platz 4 8" "platz 8 12" "platz 12 16" "platz 16 20" "bau 0" "bau 1" "bau 2" "bau 3" "bau 4" "bau 5" "bau 6" "bau 7" "bau 8" "bau 9" "bau 10" "bau 11" "bau 12" "bau 2 7 pickup" "bau 3 7 pickup" "bau 2 7 bus" "bau 3 7 bus" "bau 2 12 safari" "bau 3 12 safari" "bau 2 12 berge" "bau 3 12 berge" "bau 2 5 motorrad" "bau 3 5 motorrad"; do jobs+=("aufbau $p"); done ;;
    bruecke) for k in motorrad safari pickup bus berge gelaende; do for b in 0 1; do jobs+=("bruecke 3 $k $b"); done; done; jobs+=("bruecke 12 gelaende 0" "bruecke 7 berge 1" "bruecke 3 laden" "bruecke 9 laden") ;;
    verkehr) for p in "begegnung 3" "begegnung 7" "sperre 3" "sperre 5" "sperre 9" "strecken 3" "strecken 12" "ablauf 3" "hupe 3"; do jobs+=("verkehr $p"); done ;;
    wegesrand) for p in "plaetze 3" "plaetze 7" "plaetze 12" "ablauf 3" "ablauf 7" "ablauf 12" "motorrad 3" "regeln 3"; do jobs+=("wegesrand $p"); done ;;
    schaden) for p in gelaende motorrad safari pickup bus berge spiel; do jobs+=("schaden $p"); done ;;
    bergung) for p in bus auto; do jobs+=("bergung $p"); done ;;
    gangart) for p in 3 kurven einsatz seil arbeit; do jobs+=("gangart $p"); done ;;
    steigen) for k in gelaende motorrad safari pickup bus berge; do jobs+=("steigen $k"); done ;;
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
  lim=$TEST_LIMIT; [ "$j" = attract ] && lim=300     # spielt alle Szenen durch
  TEST_LIMIT=$lim godot --headless --fixed-fps 60 --path . res://tests/runner.tscn -- $j >"out/log/$(echo "$j" | tr " /" "_-").txt" 2>&1 &
done
wait
bad=0
for f in out/log/*.txt; do
  if grep -q "== BESTANDEN" "$f" && ! grep -q "SCRIPT ERROR" "$f"; then echo "bestanden  $(basename "$f" .txt)"; else echo "FEHLER     $(basename "$f" .txt)"; bad=1; fi
done
exit $bad
