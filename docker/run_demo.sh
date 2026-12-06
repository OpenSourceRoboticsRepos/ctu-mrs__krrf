#!/bin/bash
# Headless KRRF demo / mini-benchmark (car-like robot, paper parameters from src/testing_KRRF.sh).
#
# Usage (inside the image; it is the ENTRYPOINT):
#   run_demo.sh                       -> benchmark: 5 maps x {5,20} targets x SEEDS seeds
#   run_demo.sh MAP TARGETS [SEED]    -> single run, e.g. maps/bugtrap1.tri targets/bugtrap_50.txt
# Env: SEEDS (default 3), OUT (default /out, created if missing).
# Each run: KRRF forest growth -> LKH TSP over the forest's connection costs -> guided
# kinodynamic tour. A run fails if the stat file reports the failure sentinel
# (Final_path_length=1e7) or no tour file is produced.
# Prints "[demo] RESULT: PASS|FAIL".
set -u
OUT=${OUT:-/out}
SEEDS=${SEEDS:-3}
mkdir -p "$OUT"
cd /opt/krrf/src

# Paper benchmark parameters (src/testing_KRRF.sh) + -amax.
# -amax is the total number of guided-segment attempts in KRRF::generate_TSP_guiding
# (one attempt per loop iteration, each success advances one tour segment), so it must
# be >= number of targets. testing_KRRF.sh leaves it at its default 1 (always fails for
# >1 target) and run_krrf.sh hard-codes 10 (always fails for >10 targets). We use
# AMAX (env) if set, else max(10, 3 x #targets).
PARAMS="-problem 0 -iters 1 -dtg 50 -mxtime 1.5 -mcp 10 -exprob 0.7 -regexpl 100 -size 5000 -robot :I10x50"

declare -a RUNS
if [ $# -ge 2 ]; then
    RUNS=("$1|$2|${3:-100001}|1")
else
    for spec in potholes.fig:potholes.fig bugtrap1:bugtrap bigBT:bigBT elkoMap:elkoMap empty1600:empty1600; do
        m=${spec%%:*}; t=${spec##*:}
        for n in 5 20; do
            for ((s=0; s<SEEDS; s++)); do
                draw=0; [ $s -eq 0 ] && draw=1
                RUNS+=("maps/$m.tri|targets/${t}_$n.txt|$((100001 + 100*s))|$draw")
            done
        done
    done
fi

printf "%-18s %6s %4s %6s %12s %9s %7s  %s\n" "instance" "seed" "amax" "status" "length" "time[s]" "nodes" "TSP order (LKH)"
nfail=0; ntot=0
for r in "${RUNS[@]}"; do
    IFS='|' read -r map tgt seed draw <<< "$r"
    name=$(basename "$tgt" .txt)_s$seed
    rm -f "$name".* "${name}_out.txt"
    ntg=$(grep -c '[0-9]' "$tgt")
    amax=${AMAX:-$(( 3*ntg > 10 ? 3*ntg : 10 ))}
    ./test_krrf 1 -srand "$seed" -map "$map" -target "$tgt" $PARAMS -amax "$amax" -draw "$draw" -pt 2 -o "$name" > "$OUT/$name.stdout" 2>&1
    rc=$?
    ntot=$((ntot+1))
    stat=$(cat "$name.stat" 2>/dev/null | tr -d '\n')
    len=$(sed -n 's/.*Final_path_length=\([^;]*\);.*/\1/p' <<< "$stat")
    tim=$(sed -n 's/.*Final_Time=\([^;]*\);.*/\1/p' <<< "$stat")
    nodes=$(sed -n 's/.*NodesKRRF=\([^;]*\);.*/\1/p' <<< "$stat")
    order=$(sed -n '/TOUR_SECTION/,/^-1/p' "${name}_out.txt" 2>/dev/null | grep -v "TOUR_SECTION\|^-1" | tr '\n' ' ' | cut -c1-40)
    status=ok
    if [ $rc -ne 0 ] || [ -z "$len" ] || [ "$len" = "10000000" ] || [ "$len" = "1e+07" ] || [ ! -s "$name.nodes" ]; then
        status=FAIL; nfail=$((nfail+1))
    fi
    printf "%-18s %6s %4s %6s %12s %9s %7s  %s\n" "$(basename "$tgt" .txt)" "$seed" "$amax" "$status" "${len:--}" "${tim:--}" "${nodes:--}" "$order"
    cp -f "$name".stat "$name".nodes "${name}_out.txt" "$OUT/" 2>/dev/null
    if [ "$draw" = 1 ]; then
        last=$(ls "$name".0*.pdf 2>/dev/null | sort | tail -n 1)
        if [ -n "$last" ]; then
            cp -f "$last" "$OUT/${name}_final.pdf"
            pdftoppm -png -r 60 -singlefile "$last" "$OUT/${name}_final" 2>/dev/null
        fi
    fi
    rm -f "$name".* "${name}_out.txt"
done
chmod -R a+rw "$OUT" 2>/dev/null

echo "[demo] $((ntot-nfail))/$ntot multi-goal kinodynamic tours found (outputs in $OUT)"
if [ $nfail -eq 0 ] && [ $ntot -gt 0 ]; then
    echo "[demo] RESULT: PASS"; exit 0
else
    echo "[demo] RESULT: FAIL"; exit 1
fi
