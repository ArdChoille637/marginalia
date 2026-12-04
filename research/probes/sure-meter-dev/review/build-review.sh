#!/bin/sh
# research/27 review fixes: rebuilds the extra development probes (shell and awk only). Development works only
# (research/27 §5: marginalia-build/pdtext/zim-verse, zim-verse-dev, zim-verse2), plus Scott's Marmion canto
# introductions (iambic 4; zim-verse-dev/marmion.txt), which tuning hadn't used. Big files are rebuilt, not kept in git.
#   stanzas-full.tsv  every whole stanza of works-x.tsv (works.tsv + Marmion's six introductions), no 40-line cap
#   win2/3/4.tsv      every 2-, 3- and 4-line window inside a stanza (win.awk)
#   dev-tercets.tsv   the first 3 lines of a stanza, at most 30 per work by position (pick-tercets.awk) — kept in git
#   heldout.tsv       works.tsv stanzas that pick.awk left out of tuning (heldout.awk)
#   probe.tsv         the review's cases: Locksley Hall growing, blank line after every line, titles, mixed stanzas
#   mix.tsv           m lines of one work + a blank line + a stanza of another (mkmix.sh)
#   multi.tsv         2 or 3 consecutive stanzas of one work (multi.awk)
#   devdbl.tsv        ../dev-stanzas.tsv with a blank line after every line
set -eu
here=$(cd "$(dirname "$0")" && pwd); cd "$here"
src=/Volumes/ExtSSD/Claude/marginalia-build/pdtext
while IFS="$(printf '\t')" read -r w f s e l c; do
  awk -v cap=0 -v work="$w" -v label="$l" -v start="$s" -v end="$e" -v cont="$c" -f cut-all.awk "$src/$f"
done < works-x.tsv > stanzas-full.tsv
tail -n +2 ../works.tsv | while IFS="$(printf '\t')" read -r w f s e l c; do
  awk -v cap=40 -v work="$w" -v label="$l" -v start="$s" -v end="$e" -v cont="$c" -f cut-all.awk "$src/$f"
done > st40.tsv
for w in 2 3 4; do awk -v w=$w -v step=1 -f win.awk stanzas-full.tsv > win$w.tsv; done
awk -f pick-tercets.awk win3.tsv win3.tsv > dev-tercets.tsv
awk -f heldout.awk ../dev-stanzas.tsv st40.tsv > heldout.tsv
sh mkprobe.sh > probe.tsv
sh mkmix.sh > mix.tsv
{ awk -v g=2 -f multi.awk stanzas-full.tsv; awk -v g=3 -f multi.awk stanzas-full.tsv | tail -n +2; } > multi.tsv
awk -F'\t' 'BEGIN { OFS = "\t" } NR == 1 { print; next } $1 == p { print $1, $2, "" } { print; p = $1 }' ../dev-stanzas.tsv > devdbl.tsv
for f in win2 win3 win4 dev-tercets heldout probe mix multi devdbl; do
  echo "$f: $(tail -n +2 $f.tsv | cut -f1 | uniq | wc -l | tr -d ' ') passages"
done
