#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
git diff --check
git diff --cached --check
engine=${GODOT:-godot}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
check() {
    local name=$1 limit=$2 summary=$3
    shift 3
    timeout "$limit" "$engine" --headless --path . "$@" 2>&1 | tee "$tmp/$name.log"
    if grep -E 'SCRIPT ERROR|Parse Error|^FAIL|^ERROR:' "$tmp/$name.log"; then exit 1; fi
    grep -Eq "$summary" "$tmp/$name.log"
}
check import 300 'Godot Engine v4\.3\.' --import
check smoke 700 '^ИТОГО: пройдено [1-9][0-9]*, провалено 0$' res://tests/smoke.tscn
check major 300 '^MAJOR checks=[1-9][0-9]* failures=0$' res://tests/major.tscn
check regions 300 '^PASS region mode 2$' res://tests/regions.tscn
