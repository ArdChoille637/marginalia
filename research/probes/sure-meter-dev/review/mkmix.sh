#!/bin/sh
# Mixed passages: m contiguous lines of work A (from a stanza start), blank line, first k lines of stanza B of another
# work. Label x (any name is wrong: the appended stanza doesn't follow A's meter). Out: id label line.
set -eu
S=stanzas-full.tsv
echo "id	label	line"
for A in hiawatha pope ulysses andromeda standish locksley marmion1 sonnets; do
 for B in riders-001 riders-010 patterns-001 myself-002 ferry-003 ulysses-001 hiawatha-002 gilpin-003 pope-002 lochinvar-001 standish-002 selkirk-001 andromeda-002; do
  case "$B" in "$A"-*) continue;; esac
  for m in 8 12 16 20; do
   for k in 3 4 5; do
    { awk -F'\t' -v w="$A" -v m=$m '$3==w && c<m {print $6; c++}' $S; echo; awk -F'\t' -v p="$B" -v k=$k '$1==p && $5<=k {print $6}' $S; } |
      awk -v id="mix-$A-$m-$B-$k" 'BEGIN{OFS="\t"} {print id, "x", $0}'
   done
  done
 done
done
