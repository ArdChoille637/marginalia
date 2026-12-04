#!/bin/sh
# research/27 review fixes: runs detect-passage on every probe built by build-review.sh and scores it with
# ../score-dev.awk (labels x: any name is wrong; free: any name is false). Writes review-score.txt.
# Labels are per work (one labeller, development only). Two known label limits: window labels for sonnets-145 say
# iambic 5 (it is the tetrameter sonnet: iambic 4 is right), and Hood's "Bridge of Sighs" is labelled dactylic 2 though
# some of its lines are anapestic 2 (sighs-011 from line 2).
set -eu
here=$(cd "$(dirname "$0")" && pwd); cd "$here"
bin=${PRONOUNCE:-/Volumes/ExtSSD/Claude/marginalia-build/c2-build/release/marginalia-pronounce}
for f in dev-tercets heldout probe multi devdbl win2 win3 win4 mix; do "$bin" detect-passage $f.tsv > $f-run.tsv 2>/dev/null; done
{
  for f in dev-tercets heldout multi devdbl win2 win3 win4; do echo "== $f"; awk -f ../score-dev.awk $f.tsv $f-run.tsv; echo; done
  echo "== mix (m lines of one work, a blank line, a stanza of another work with another label: any name is wrong)"
  awk -F'\t' 'NR == FNR { lab[$3] = $2; next } FNR > 1 { split($1, a, "-"); if (lab[a[2]] != lab[a[4]]) { n++; if ($2 != "none") { c++; l = l "\n  " $1 "\t" $2 } } }
    END { printf "%d of %d named%s\n", c, n, l }' stanzas-full.tsv mix-run.tsv
  echo
  echo "== probe (the review's cases): id, label, call, reason"
  awk -F'\t' 'NR == FNR { if (FNR > 1) lab[$1] = $2; next } FNR > 1 { print "  " $1 "\t" lab[$1] "\t" $2 "\t" $6 }' probe.tsv probe-run.tsv
} > review-score.txt
cat review-score.txt | grep -v '^  \(WRONG\|FALSE\|MIXED\|NOTSURE\)' | head -80
