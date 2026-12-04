#!/bin/sh
# Composite development probes (research/27 review findings). Out: id \t label \t line; empty line cell = stanza break.
set -eu
S=stanzas-full.tsv
# lines of stanza pid, from a to b (1-based)
L() { awk -F'\t' -v p="$1" -v a="$2" -v b="$3" '$1==p && $5>=a && $5<=b {print $6}' $S; }
# contiguous lines of a work from the top (across stanzas), first m
W() { awk -F'\t' -v w="$1" -v m="$2" '$3==w && c<m {print $6; c++}' $S; }
# lines of a work from the top keeping stanza breaks, first m verse lines
WS() { awk -F'\t' -v w="$1" -v m="$2" '$3==w && c<m { if (p!="" && $1!=p) print ""; print $6; p=$1; c++ }' $S; }
emit() { id=$1; lab=$2; awk -v id="$id" -v lab="$lab" 'BEGIN{OFS="\t"} {print id, lab, $0}'; }
dbl() { awk 'NR>1{print ""} {print}'; }
echo "id	label	line"
for m in 2 3 4 6 8 12 20 40; do W locksley $m | emit lock-$m trochaic:8; done
for m in 8 40; do WS locksley $m | emit lockc-$m trochaic:8; done
L hiawatha-001 1 9 | emit hia9 trochaic:4
L hiawatha-001 1 9 | dbl | emit hia9-dbl trochaic:4
L marmion1-001 1 6 | emit marm6 iambic:4
L marmion1-001 1 6 | dbl | emit marm6-dbl iambic:4
L lochinvar-001 1 6 | emit loch6 anapestic:4
L lochinvar-001 1 6 | dbl | emit loch6-dbl anapestic:4
L ulysses-001 1 8 | dbl | emit uly8-dbl iambic:5
for m in 4 8; do { echo "Canto I"; echo; W pope $m; } | emit pope$m-title iambic:5; W pope $m | emit pope$m iambic:5; done
for m in 4 8; do { echo "ANDROMEDA"; echo; W andromeda $m; } | emit andr$m-title dactylic:6; W andromeda $m | emit andr$m dactylic:6; done
for m in 6 12 24; do { echo "Ulysses"; echo; W ulysses $m; } | emit uly$m-title iambic:5; W ulysses $m | emit uly$m iambic:5; done
{ echo "John Gilpin"; echo; WS gilpin 8; } | emit gilp8-title common
WS gilpin 8 | emit gilp8 common
{ L ulysses-001 1 20; echo; L riders-001 1 5; } | emit mix-uly-riders x
{ L hiawatha-001 1 16; echo; L ulysses-001 1 4; } | emit mix-hia-uly x
{ L ulysses-001 1 12; echo; L gilpin-002 1 4; } | emit mix-uly-gilpin x
{ L pope-001 1 8; echo; L patterns-001 1 6; } | emit mix-pope-patterns x
