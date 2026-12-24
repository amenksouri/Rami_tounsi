#!/bin/sh
# Dev helper: parse-check quickly, then run. tools/run.sh [driver args]
G="${GODOT:-/e/Godot/Godot_v4.8-stable_win64_console.exe}"
timeout 60 "$G" --headless --path . --import >/dev/null 2>&1   # refresh the class list
E=$(timeout 40 "$G" --headless --path . --quit-after 3 2>&1 | grep -A2 -E "SCRIPT ERROR|SHADER ERROR|Failed")
[ -n "$E" ] && { echo "$E" | head -20; exit 1; }
[ $# -gt 0 ] && timeout 100 "$G" --path . -- "$@" 2>&1 | grep -v "^$"
exit 0
