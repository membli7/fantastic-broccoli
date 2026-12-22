#!/usr/bin/env bash
# Godot 4.8, real time. Run from any working directory.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
out=$(mktemp -d "$PWD/build/convoy-XXXXXX")
echo "Convoy logs in $out"
pids=()
for role in host a b; do
    args=()
    if [[ $role == b ]]; then args+=(--touch); fi
    XDG_DATA_HOME="$out/$role" timeout 60 godot --headless --script tests/ConvoyRun.gd -- "$role" "${args[@]}" >"$out/$role.log" 2>&1 &
    pids+=("$!")
    if [[ $role == host ]]; then sleep 0.6; fi
done
result=0
for pid in "${pids[@]}"; do
    wait "$pid" || result=1
done
for role in host a b; do
    log="$out/$role.log"
    cat "$log"
    grep -q "^CONVOY_OK $role$" "$log" || result=1
    if grep -q 'ERROR:' "$log"; then result=1; fi
done
# Each process must agree on the exact millisecond times, regardless of local names.
if [[ $(sed -n 's/.*classification \(\[[^]]*\]\).*/\1/p' "$out"/*.log | sort -u | wc -l) -ne 1 ]]; then
    echo "Ridge 400 classification mismatch" >&2
    result=1
fi
exit "$result"
