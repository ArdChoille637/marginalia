#!/bin/zsh
# usage: passes.sh <binary> <outdir>
B=$1; O=$2; P=/Volumes/ExtSSD/Claude/marginalia-beats/research/probes/scansion-fixes/passages
for f in andromeda whitman; do
  for m in "--meter iambic:5" "--meter dactylic:6" "--common" "--plain" "--meter anapestic:4" "--meter trochaic:4" "--meter iambic:3"; do
    tag=$(echo "$m" | sed 's/[^a-z0-9]//g')
    $B scan-passage ${=m} $P/$f-40.txt 2>/dev/null | grep -v "scanPassage .* ms" > $O/pass-$f-$tag.txt
  done
done
