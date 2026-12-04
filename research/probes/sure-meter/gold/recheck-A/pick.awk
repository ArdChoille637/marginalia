# input: stanza rows (idx st en n h first); vars K. eligible = n>=2 && h==0
$4>=2 && $5==0 && $6 !~ /^(\*|\[Footnote|\([0-9]+\) )/ { e++; row[e]=$0 }
END { printf "S=%d K=%d\n", e, K > "/dev/stderr"; for (i=1;i<=K;i++) { p=int((i-0.5)*e/K)+1; print p"\t"row[p] } }
