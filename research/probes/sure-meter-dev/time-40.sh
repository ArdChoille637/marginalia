#!/bin/sh
# research/27 speed check on development passages: research/25's two 40-line passages, five fresh processes each.
# Prints each run's detection-plus-scan time (detect-passage's ms column; the index load is timed apart).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
bin=${PRONOUNCE:-/Volumes/ExtSSD/Claude/marginalia-build/c2-build/release/marginalia-pronounce}
tmp=${TMPDIR:-/tmp}/time40.$$; mkdir -p "$tmp"; trap 'rm -rf "$tmp"' EXIT
for w in andromeda whitman; do
  { echo "$w-40"; cat "$here/../scansion-fixes/passages/$w-40.txt"; } > "$tmp/$w.txt"
  for i in 1 2 3 4 5; do
    printf '%s-40 run %d: ' "$w" "$i"
    "$bin" detect-passage "$tmp/$w.txt" 2>/dev/null | tail -1 | awk -F'\t' '{print $3 " ms, " $4 " lines, call " $2}'
  done
done
