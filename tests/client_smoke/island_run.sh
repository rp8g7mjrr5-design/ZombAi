#!/usr/bin/env bash
# The render budget on generated islands: draws the heaviest views of a few seeds
# (tests/client_smoke/island_budget.gd) at noon and night and fails when one is over the island's
# ceilings. The views and the ceilings are under "island" in render_baseline.json. The client
# smoke test (run.sh) only measures Ashgrove's spawn, so before this an island over budget went
# unseen until somebody measured by hand. One process a seed, side by side: about a minute.
#   tests/client_smoke/island_run.sh [output folder]
# Needs xvfb-run and Mesa (software OpenGL).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$REPO/build/client-smoke/island}"
GODOT="${GODOT:-godot}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)" # Godot changes into the project folder, so every path it gets must be absolute
rm -f "$OUT"/*.json "$OUT"/*.log

SEEDS="$(python3 -c '
import json, sys
for seed, views in json.load(open(sys.argv[1]))["island"]["views"].items():
    print(seed + ":" + ",".join(views))
' "$REPO/tests/client_smoke/render_baseline.json")"

args=()
for s in $SEEDS; do
  seed="${s%%:*}"
  timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --rendering-driver opengl3 --audio-driver Dummy \
    --path "$REPO/game" -s "$REPO/tests/client_smoke/island_budget.gd" -- --out="$OUT/$seed.json" --seed="$seed" \
    --view="${s#*:}" > "$OUT/$seed.log" 2>&1 &
  args+=(--island "$OUT/$seed.json")
  sleep 1 # xvfb-run -a picks a free display by looking, so two at the same instant can collide
done
wait

fail=0
python3 "$REPO/tests/client_smoke/render_budget.py" "${args[@]}" --out "$OUT/island_stats.json" || fail=1
if grep -hE "SCRIPT ERROR|Parse Error|Compile Error" "$OUT"/*.log; then fail=1; fi
[ $fail -eq 0 ] || tail -n 40 "$OUT"/*.log
exit $fail
