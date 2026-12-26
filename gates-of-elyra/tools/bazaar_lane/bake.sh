#!/bin/sh
# The whole Bazaar: bake.sh <work dir> [samples]. About ten minutes on four cores.
cd "$(dirname "$0")"; export Q=${2:-12}; mkdir -p "$1"; python3 scene.py "$1" >"$1/s.log" 2>&1
L=$(tail -1 "$1/s.log" | sed 's/.*; _ //; s/ground//'); T=2 python3 bake.py "$1" ground >"$1/a.log" 2>&1 & T=2 python3 bake.py "$1" $L >"$1/b.log" 2>&1; wait
grep -h "Traceback\|Error:" "$1"/?.log; python3 ink.py "$1" ../../assets/sprites/line preview
