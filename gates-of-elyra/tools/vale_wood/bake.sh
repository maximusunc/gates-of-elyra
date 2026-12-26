#!/bin/sh
# Every picture that stands in the Vale: bake.sh <work dir> [samples]. About six minutes on four cores (see README.md).
cd "$(dirname "$0")"; W=$1; mkdir -p "$W/l"; N=$(python3 -c "from things import T; print(*T)" 2>/dev/null | tail -1)
for i in 0 1 2 3; do T=1 python3 bake.py "$W" ${2:-12} $(echo $N | tr ' ' '\n' | awk "NR%4==$i") >"$W/l/$i.log" 2>&1 & done; wait
grep -h "Traceback\|Error" "$W"/l/?.log; python3 paint.py "$W" ${OUT:-../../assets/sprites/vale}
