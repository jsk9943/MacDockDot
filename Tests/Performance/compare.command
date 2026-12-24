#!/bin/zsh
# Run from a clone with the original 1.4.0 source commit available.
set -euo pipefail
cd "${0:A:h}/../.."
mkdir -p .build/cache
work=$(mktemp -d "$PWD/.build/performance.XXXXXXXX")
base=71070ac
duration=12
extra=""
flags=()
if [[ "${1:-}" == --prediction ]]; then
    base=d639dac
    duration=6
    extra=",projected_icons"
    flags=(--prediction)
fi
git archive "$base" Sources | tar -xf - -C "$work"
python3 Tests/Performance/compile.py "$work/Sources" "$work/baseline"
python3 Tests/Performance/compile.py Sources "$work/current"
echo "Results: $work/results.csv"
echo 'version,scenario,seconds,cpu_pct,peak_mib,ticks,reads,samples,draws,hides'"$extra" > "$work/results.csv"
for i in 1 2 3; do
    for version in baseline current; do
        scenarios=(idle active)
        if [[ "${1:-}" == --prediction ]]; then
            scenarios+=(sweep sweep-low)
        elif [[ "$version" == current ]]; then
            scenarios+=(low)
        fi
        for scenario in "${scenarios[@]}"; do
            row=$("$work/$version/replay" "$scenario" "$duration" "${flags[@]}")
            [[ "$row" == "$scenario,"* ]] || { echo "No replay data" >&2; exit 1; }
            echo "$version,$row" | tee -a "$work/results.csv"
        done
    done
done
