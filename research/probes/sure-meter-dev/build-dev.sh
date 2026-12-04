#!/bin/sh
# Rebuilds research/27's development passages (shell and awk only):
#   stanza-lines.tsv  every stanza of every work in works.tsv (cut-stanzas.awk; intermediate, not kept in git)
#   dev-stanzas.tsv   at most 30 stanzas per work (Song of Myself 40, Black Riders and the Mariner all), by position (pick.awk)
#   r23-windows.tsv   research/23's 120 windows as passages (r23-windows.awk)
# Sources: marginalia-build/pdtext/zim-verse, zim-verse-dev, zim-verse2 (development works only, research/27 §5).
set -eu
here=$(cd "$(dirname "$0")" && pwd); cd "$here"
src=/Volumes/ExtSSD/Claude/marginalia-build/pdtext
tail -n +2 works.tsv | while IFS="$(printf '\t')" read -r w f s e l c; do
  awk -v work="$w" -v label="$l" -v start="$s" -v end="$e" -v cont="$c" -f cut-stanzas.awk "$src/$f"
done > stanza-lines.tsv
awk -f pick.awk stanza-lines.tsv stanza-lines.tsv > dev-stanzas.tsv
awk -f r23-windows.awk ../scansion2/test-lines.tsv > r23-windows.tsv
echo "dev-stanzas: $(tail -n +2 dev-stanzas.tsv | cut -f1 | sort -u | wc -l | tr -d ' ') passages; r23-windows: $(tail -n +2 r23-windows.tsv | cut -f1 | sort -u | wc -l | tr -d ' ') passages"
