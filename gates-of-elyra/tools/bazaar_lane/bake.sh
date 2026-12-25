#!/bin/sh
# The whole lane: bake.sh <work dir> [samples]. A few minutes on four cores.
cd "$(dirname "$0")"; export Q=${2:-14} T=2; mkdir -p "$1"
python3 lane.py "$1" ground wall tea >"$1/a.log" 2>&1 &
python3 lane.py "$1" front >"$1/b.log" 2>&1 &
python3 lane.py "$1" back fountain tree_w tree_e tree_m post >"$1/c.log" 2>&1 &
python3 lane.py "$1" barrow carpet_pots carpet_cushions portal >"$1/d.log" 2>&1 &
wait; grep -h "Traceback\|Error:" "$1"/?.log; python3 ink.py "$1" ../../assets/sprites/line preview
