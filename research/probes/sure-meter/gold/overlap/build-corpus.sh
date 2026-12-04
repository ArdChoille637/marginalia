#!/bin/sh
# research/27 overlap check: rebuild the corpus and run the line check (plain shell + awk; no Python, no downloads).
# usage: sh build-corpus.sh <outdir>     then: awk -f overlap.awk candidate-lines.tsv <outdir>/corpus.txt > hits.tsv 2> summary.txt
# Sources: every text blob in the repo object store (all branches, all history, unreachable too); the other worktrees'
# and the ExtSSD clone's working files (read only); pdtext, scansion2-test, reviews, zimtext; promptprobe and demo notes.
set -e
OUT=${1:?outdir}; mkdir -p "$OUT"; C="$OUT/corpus.txt"; : > "$C"
R=/Users/home/Claude/marginalia; B=/Volumes/ExtSSD/Claude/marginalia-build
cd "$R"
git cat-file --batch-all-objects --batch-check='%(objectname) %(objecttype)' | awk '$2=="blob"{print $1}' > "$OUT/blobs.txt"
git rev-list --all --objects | awk 'NF>=2{print $1" "$2}' | sort -u -k1,1 > "$OUT/blobpaths.txt"
while read b; do
  p=$(grep -m1 "^$b " "$OUT/blobpaths.txt" | cut -d' ' -f2-); [ -z "$p" ] && p="(unreachable)"
  z=$(git cat-file -p "$b" | head -c 8000 | tr -cd '\000' | wc -c); [ "$z" -gt 0 ] && continue
  echo "@@SRC git:$(echo $b | cut -c1-10):$p" >> "$C"; git cat-file -p "$b" >> "$C"; echo >> "$C"
done < "$OUT/blobs.txt"
add() { z=$(head -c 8000 "$1" | tr -cd '\000' | wc -c); [ "$z" -gt 0 ] && return 0; echo "@@SRC file:$1" >> "$C"; cat "$1" >> "$C"; echo >> "$C"; }
{ for root in /Volumes/ExtSSD/Claude/marginalia-beats /Volumes/ExtSSD/Claude/marginalia-rhyme /Volumes/ExtSSD/Claude/marginalia-lock /Volumes/ExtSSD/Claude/marginalia; do
    find "$root" \( -name .git -o -name .build -o -name "*.app" \) -prune -o -type f -size -20M \( -name "*.md" -o -name "*.txt" -o -name "*.tsv" -o -name "*.swift" -o -name "*.sh" -o -name "*.awk" -o -name "*.json" -o -name "*.html" \) -print; done
  find $B/pdtext $B/scansion2-test $B/reviews $B/zimtext -type f -print
  find $B/promptprobe $B/demo -maxdepth 3 \( -name .build -o -name "*.app" \) -prune -o -type f \( -name "*.md" -o -name "*.swift" -o -name "*.txt" -o -name "*.tsv" -o -name "*.json" \) -print; } > "$OUT/files-extra.txt"
while IFS= read -r f; do add "$f"; done < "$OUT/files-extra.txt"
grep -c '^@@SRC' "$C"; shasum -a 256 "$C"
