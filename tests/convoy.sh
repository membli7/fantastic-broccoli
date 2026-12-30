#!/usr/bin/env bash
# Godot 4.8, real time. Run from any working directory.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
out=$(mktemp -d "$PWD/build/convoy-XXXXXX")
echo "Convoy logs in $out"
script=ConvoyRun
roles=(host a b)
if [[ ${CONVOY_LAUNCH:-0} != 0 ]]; then script=LaunchRun; fi
if [[ ${CONVOY_LAUNCH:-0} == duo ]]; then roles=(host b); fi
if [[ ${CONVOY_LAUNCH:-0} == pair ]]; then script=PairRun; fi
if [[ ${CONVOY_WEAVE:-0} == 1 ]]; then script=WeaveRun; roles=(host a b); fi
pids=()
for role in "${roles[@]}"; do
    args=()
    if [[ $role == b ]]; then args+=(--touch); fi
    XDG_DATA_HOME="$out/$role" timeout 60 godot --headless --script "tests/$script.gd" -- "$role" "${args[@]}" >"$out/$role.log" 2>&1 &
    pids+=("$!")
    if [[ $role == host ]]; then sleep 0.6; fi
done
result=0
for pid in "${pids[@]}"; do
    wait "$pid" || result=1
done
for role in "${roles[@]}"; do
    log="$out/$role.log"
    cat "$log"
    grep -q "^CONVOY_OK $role$" "$log" || result=1
    grep -q "^$role classification " "$log" || result=1
    if [[ $script == LaunchRun || $script == PairRun ]]; then
        grep -q "^$role splits " "$log" || result=1
    fi
    if grep -q 'ERROR:' "$log"; then result=1; fi
done
# Each process must agree on the exact scores or millisecond times, regardless of local names.
if [[ $(sed -n 's/.*classification \(\[[^]]*\]\).*/\1/p' "$out"/*.log | sort -u | wc -l) -ne 1 ]]; then
    echo "Convoy classification mismatch" >&2
    result=1
fi
if [[ $script == LaunchRun || $script == PairRun ]]; then
    # Also compare the full intermediate table on racers and spectators.
    if [[ $(sed -n 's/^[^ ]* splits //p' "$out"/*.log | sort -u | wc -l) -ne 1 ]]; then
        echo "Convoy sector mismatch" >&2
        result=1
    fi
fi
exit "$result"
