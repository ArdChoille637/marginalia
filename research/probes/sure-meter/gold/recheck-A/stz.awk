# usage: awk -v B=book -v S=start -v E=end -f stz.awk whole.tsv book.txt
# prints stanzas: idx start end nlines nhits | first line
FNR==NR { if ($1==B) hit[$2]=1; next }
FNR<S || FNR>E { next }
function flush() { if (n>0) { k++; printf "%d\t%d\t%d\t%d\t%d\t%s\n", k, st, en, n, h, first } n=0; h=0 }
{ line=$0; t=line; gsub(/^[ \t]+|[ \t]+$/,"",t)
  sep = (X != "" && t ~ X) || (t=="" && !D) || (line ~ /^ {20,}[A-Z][a-z]+\.$/) || (t != "" && t !~ /[A-Za-z]/) || (t ~ /^[IVXLC]+\.?$/) || (t ~ /^[0-9]+\.?$/) || (t !~ /[a-z]/ && t ~ /[A-Z]/)
  if (sep) { flush(); next }
  if (t=="") next
  if (n==0) { st=FNR; first=substr(t,1,60) } en=FNR; if (!(W && line ~ /^            [^ ]/)) n++; if (FNR in hit) h++ }
END { flush() }
